import Toybox.Lang;

// 8-colour MIP screens (Forerunner 55): mid tones are faked with concentric 1-px stripes.
module Device {
    const COLORS64 = false;
    const SECONDARY = 0xFFFFFF;   // secondary text (no greys on 8 colours)

    // Smooth sky colours need 64 colours; unused here.
    function skyColor(alt as Float, k as Number) as Number {
        return 0x000000;
    }

    // Palette for the cached frame bitmap.
    function framePalette() as Array<Number>? {
        return [0x000000, 0x0000FF, 0x00FF00, 0x00FFFF, 0xFF0000, 0xFF00FF, 0xFFFF00, 0xFFFFFF] as Array<Number>;
    }

    // Ring stripe colours per light band, outer to inner, repeating. 0x000000 = not drawn.
    function stripes(band as Number) as Array<Number> {
        switch (band) {
            case Sky.NIGHT:    return [0x000000, 0x000000, 0x0000FF] as Array<Number>;
            case Sky.ASTRO:    return [0x0000FF, 0x000000] as Array<Number>;
            case Sky.NAUTICAL: return [0x0000FF] as Array<Number>;
            case Sky.CIVIL:    return [0x0000FF, 0xFF00FF] as Array<Number>;
            case Sky.GOLDEN:   return [0xFF0000, 0xFFFF00] as Array<Number>;
            default:           return [0x00FFFF] as Array<Number>;
        }
    }
}
