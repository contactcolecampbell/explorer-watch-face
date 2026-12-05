import Toybox.Application;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Weather;

// Where the user is: the most recently reported location wins, so the face follows them
// when they travel. Candidates are [lat, lon, epochSeconds].
module LocationSource {
    const STORAGE_KEY = "loc";

    // Returns [lat, lon] in degrees, or null if no location has ever been reported.
    // manual: [lat, lon] from settings when UseManualLocation is on, otherwise null.
    function get(manual as Array<Numeric>?) as Array<Double>? {
        if (manual != null) {
            return [manual[0].toDouble(), manual[1].toDouble()];
        }
        var stored = Application.Storage.getValue(STORAGE_KEY) as Array<Numeric>?;
        var best = pickFreshest([gpsCandidate(), weatherCandidate(), stored]);
        if (best == null) {
            return null;
        }
        if (stored == null || best[2] != stored[2] || best[0] != stored[0] || best[1] != stored[1]) {
            Application.Storage.setValue(STORAGE_KEY, best);
        }
        return [best[0].toDouble(), best[1].toDouble()];
    }

    // The watch's last GPS fix (for example from a run).
    function gpsCandidate() as Array<Numeric>? {
        var info = Position.getInfo();
        if (info.accuracy == Position.QUALITY_NOT_AVAILABLE || info.position == null) {
            return null;
        }
        var deg = (info.position as Position.Location).toDegrees();
        var when = info.when;
        return [deg[0], deg[1], when != null ? when.value() : 0];
    }

    // The location of the phone's latest weather report.
    function weatherCandidate() as Array<Numeric>? {
        if (!(Toybox has :Weather)) {
            return null;
        }
        var cc = Weather.getCurrentConditions();
        if (cc == null || cc.observationLocationPosition == null) {
            return null;
        }
        var deg = (cc.observationLocationPosition as Position.Location).toDegrees();
        var when = cc.observationTime;
        return [deg[0], deg[1], when != null ? when.value() : 0];
    }

    function isValid(c as Array<Numeric>?) as Boolean {
        if (c == null || c.size() < 3) {
            return false;
        }
        var lat = c[0].toDouble();
        var lon = c[1].toDouble();
        if (lat < -90.0d || lat > 90.0d || lon < -180.0d || lon > 180.0d) {
            return false;
        }
        // Devices report (0,0) or (180,180) when they have no real fix.
        if (lat.abs() < 0.0001d && lon.abs() < 0.0001d) {
            return false;
        }
        return !(lat.abs() >= 179.99d && lon.abs() >= 179.99d);
    }

    // The valid candidate with the newest timestamp, or null. Ties go to the earlier entry.
    function pickFreshest(cands as Array<Array<Numeric>?>) as Array<Numeric>? {
        var best = null as Array<Numeric>?;
        for (var i = 0; i < cands.size(); i++) {
            var c = cands[i];
            if (!isValid(c)) {
                continue;
            }
            if (best == null || (c as Array<Numeric>)[2] > best[2]) {
                best = c;
            }
        }
        return best;
    }
}
