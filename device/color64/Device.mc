import Toybox.Lang;

// 64-colour MIP screens (every supported watch except the Forerunner 55): each channel is 00, 55,
// AA or FF, so the sky ring can use real night blues, violet dusk and orange golden light.
// Stripes blend neighbouring tones.
module Device {
    const COLORS64 = true;
    const SECONDARY = 0xAAAAAA;   // grey labels so white values and the time stand out

    // Sky colour by sun altitude (degrees): navy night, blue twilight, violet and rose dusk,
    // orange and gold low sun, sky blue by day. k (ring piece index) dithers between
    // neighbouring stops so transitions look smooth.
    function skyColor(alt as Float, k as Number) as Number {
        var stops = [-18.0, -12.0, -8.0, -5.0, -2.5, -0.833, 2.0, 5.0, 10.0, 20.0];
        var cols = [0x000055, 0x0000AA, 0x0055AA, 0x5555AA, 0xAA55AA, 0xFF5555, 0xFF5500, 0xFFAA00, 0x55AAFF, 0x00AAFF];
        var n = stops.size();
        if (alt <= stops[0]) {
            return cols[0];
        }
        if (alt >= stops[n - 1]) {
            return cols[n - 1];
        }
        var i = 0;
        while (alt >= stops[i + 1]) {
            i++;
        }
        var f = (alt - stops[i]) / (stops[i + 1] - stops[i]);
        var d = (k % 2 == 0) ? 0.25 : 0.75;
        return cols[f + d >= 1.0 ? i + 1 : i];
    }

    // null = the device's full palette.
    function framePalette() as Array<Number>? {
        return null;
    }

    function stripes(band as Number) as Array<Number> {
        switch (band) {
            case Sky.NIGHT:    return [0x000055] as Array<Number>;
            case Sky.ASTRO:    return [0x0000AA, 0x000055] as Array<Number>;
            case Sky.NAUTICAL: return [0x0000AA, 0x0055AA] as Array<Number>;
            case Sky.CIVIL:    return [0x5555AA, 0xAA55AA] as Array<Number>;
            case Sky.GOLDEN:   return [0xFFAA00, 0xFF5500] as Array<Number>;
            default:           return [0x55AAFF, 0x00AAFF] as Array<Number>;
        }
    }
}
