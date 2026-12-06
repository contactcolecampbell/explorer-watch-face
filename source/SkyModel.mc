import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Today's sun events and ring segments for the current location.
// Recomputed only when the local day changes, the location moves about 5 km, or invalidate().
class SkyModel {
    // SolarCalc.getTimes() result (UTC epoch seconds), null until a location is known.
    var events as Array<Number or Null>? = null;
    var segStarts as Array<Number> = [] as Array<Number>;
    var segBands as Array<Number> = [] as Array<Number>;
    var lat as Double = 0.0d;
    var lon as Double = 0.0d;
    var days as Array? = null;              // getTimes() for yesterday, today and tomorrow
    var dayLengthDelta as Number? = null;   // today's day length minus yesterday's, seconds
    var noonBand as Number = Sky.NIGHT;
    var altSamples as Array<Float>? = null;   // sun altitude at the middle of each 10-min piece

    private var _dayStart as Number = -1;

    function initialize() {
    }

    function hasData() as Boolean {
        return events != null;
    }

    function event(i as Number) as Number? {
        var ev = events;
        return ev != null ? ev[i] : null;
    }

    function invalidate() as Void {
        _dayStart = -1;
    }

    // loc: [lat, lon] from LocationSource, or null. Returns true when anything changed.
    function update(loc as Array<Double>?) as Boolean {
        if (loc == null) {
            var had = events != null;
            events = null;
            days = null;
            segStarts = [] as Array<Number>;
            segBands = [] as Array<Number>;
            _dayStart = -1;
            return had;
        }
        var today = Time.today().value();
        if (today == _dayStart && (loc[0] - lat).abs() < 0.05d && (loc[1] - lon).abs() < 0.05d) {
            return false;
        }
        _dayStart = today;
        lat = loc[0];
        lon = loc[1];

        var noon = today + 43200;
        var ev = SolarCalc.getTimes(noon, lat, lon);
        var mins = new Array<Number or Null>[10];
        for (var i = 0; i < 10; i++) {
            var e = ev[i];
            if (e != null) {
                mins[i] = localMinute(e);
            }
        }
        noonBand = Sky.bandForAltitude(SolarCalc.altitude(noon, lat, lon));
        var seg = Sky.buildSegments(mins, noonBand);
        var y = SolarCalc.getTimes(noon - 86400, lat, lon);
        days = [y, ev, SolarCalc.getTimes(noon + 86400, lat, lon)];
        var r0 = ev[SolarCalc.SUNRISE];
        var s0 = ev[SolarCalc.SUNSET];
        var r1 = y[SolarCalc.SUNRISE];
        var s1 = y[SolarCalc.SUNSET];
        dayLengthDelta = (r0 != null && s0 != null && r1 != null && s1 != null) ? (s0 - r0) - (s1 - r1) : null;
        if (Device.COLORS64) {
            var a = new Array<Float>[144];
            for (var k = 0; k < 144; k++) {
                a[k] = SolarCalc.altitude(today + k * 600 + 300, lat, lon).toFloat();
            }
            altSamples = a;
        }
        segStarts = seg[0];
        segBands = seg[1];
        events = ev;
        return true;
    }

    // Local clock minute of the day (0..1439) for a UTC epoch, honouring time zone and DST.
    static function localMinute(epoch as Number) as Number {
        var info = Gregorian.info(new Time.Moment(epoch), Time.FORMAT_SHORT);
        return (info.hour as Number) * 60 + (info.min as Number);
    }
}
