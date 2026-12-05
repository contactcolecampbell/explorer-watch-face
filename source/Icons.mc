import Toybox.Graphics;
import Toybox.Lang;

// Small icons (about 10 px) drawn with primitives: no bitmaps, no memory, crisp on MIP.
module Icons {
    enum {
        NONE, HEART, STEPS, BATTERY, BELL, FLAME, BOLT, WAVE, CLOCK, ROUTE, ACTIVE, DROP,
        SUN_UP, SUN_DOWN, W_SUN, W_CLOUD, W_RAIN, W_SNOW, DELTA,
        STAIRS, MOUNTAIN, O2, GAUGE,
        HEART_REST, THERMO, WIND, HUMID, MOON
    }

    const BLACK = 0x000000;
    const BLUE = 0x0000FF;
    const GREEN = 0x00FF00;
    const CYAN = 0x00FFFF;
    const RED = 0xFF0000;
    const MAGENTA = 0xFF00FF;
    const YELLOW = 0xFFFF00;
    const WHITE = 0xFFFFFF;

    // Draws icon `id` centred on (x, y). `level` (0..1) fills the battery icon.
    function draw(dc as Graphics.Dc, id as Number, x as Number, y as Number, level as Float, dim as Boolean) as Void {
        dc.setPenWidth(1);
        switch (id) {
            case HEART:
                dc.setColor(RED, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x - 2, y - 2, 3);
                dc.fillCircle(x + 2, y - 2, 3);
                dc.fillPolygon([[x - 5, y - 1], [x + 5, y - 1], [x, y + 5]]);
                break;
            case STEPS:
                // Shoeprint: forefoot, narrow arch, heel, one groove across the forefoot.
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillEllipse(x, y - 3, 3, 4);
                dc.fillEllipse(x, y + 4, 2, 2);
                dc.fillPolygon([[x - 3, y - 1], [x + 1, y - 1], [x + 1, y + 3], [x - 2, y + 3]]);
                dc.setColor(BLACK, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(x - 3, y - 2, x + 4, y - 2);
                break;
            case BATTERY:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawRectangle(x - 6, y - 3, 11, 7);
                dc.fillRectangle(x + 5, y - 1, 2, 3);
                dc.setColor(level > 0.5 ? GREEN : (level > 0.2 ? YELLOW : RED), Graphics.COLOR_TRANSPARENT);
                var w = (level * 9).toNumber();
                if (w < 1) {
                    w = 1;
                }
                dc.fillRectangle(x - 5, y - 2, w, 5);
                break;
            case BELL:
                dc.setColor(dim ? BLUE : WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x - 5, y + 3], [x + 5, y + 3], [x + 3, y - 1], [x + 2, y - 4], [x - 2, y - 4], [x - 3, y - 1]]);
                dc.fillCircle(x, y + 4, 1);
                break;
            case FLAME:
                dc.setColor(RED, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x, y - 5], [x + 4, y + 1], [x + 2, y + 5], [x - 2, y + 5], [x - 4, y + 1]]);
                dc.setColor(YELLOW, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y + 2, 2);
                break;
            case BOLT:
            case ACTIVE:
                dc.setColor(id == BOLT ? CYAN : GREEN, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x + 2, y - 5], [x - 3, y + 1], [x, y + 1], [x - 2, y + 5], [x + 3, y - 1], [x, y - 1]]);
                break;
            case WAVE:
                dc.setColor(MAGENTA, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                dc.drawLine(x - 5, y + 1, x - 2, y - 3);
                dc.drawLine(x - 2, y - 3, x + 1, y + 3);
                dc.drawLine(x + 1, y + 3, x + 5, y - 1);
                break;
            case CLOCK:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawCircle(x, y, 5);
                dc.drawLine(x, y, x, y - 3);
                dc.drawLine(x, y, x + 3, y);
                break;
            case ROUTE:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x - 3, y + 3, 2);
                dc.fillCircle(x + 3, y - 3, 2);
                dc.drawLine(x - 3, y + 3, x + 3, y - 3);
                break;
            case DROP:
                dc.setColor(CYAN, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y + 2, 3);
                dc.fillPolygon([[x - 3, y + 1], [x + 3, y + 1], [x, y - 5]]);
                break;
            case SUN_UP:
            case SUN_DOWN:
                dc.setColor(id == SUN_UP ? YELLOW : RED, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y + 3, 3);
                dc.setColor(BLACK, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(x - 4, y + 4, 9, 3);
                dc.setColor(id == SUN_UP ? YELLOW : RED, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(x - 5, y + 4, x + 6, y + 4);
                if (id == SUN_UP) {
                    dc.fillPolygon([[x - 3, y - 2], [x + 3, y - 2], [x, y - 5]]);
                } else {
                    dc.fillPolygon([[x - 3, y - 5], [x + 3, y - 5], [x, y - 2]]);
                }
                break;
            case W_SUN:
                dc.setColor(YELLOW, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y, 3);
                dc.drawLine(x - 6, y, x + 7, y);
                dc.drawLine(x, y - 6, x, y + 7);
                break;
            case W_CLOUD:
            case W_RAIN:
            case W_SNOW:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x - 2, y - 1, 3);
                dc.fillCircle(x + 2, y - 2, 4);
                dc.fillRectangle(x - 5, y - 1, 11, 4);
                if (id == W_RAIN) {
                    dc.setColor(CYAN, Graphics.COLOR_TRANSPARENT);
                    dc.drawLine(x - 3, y + 4, x - 4, y + 6);
                    dc.drawLine(x + 1, y + 4, x, y + 6);
                    dc.drawLine(x + 5, y + 4, x + 4, y + 6);
                } else if (id == W_SNOW) {
                    dc.fillRectangle(x - 4, y + 5, 2, 2);
                    dc.fillRectangle(x, y + 5, 2, 2);
                    dc.fillRectangle(x + 4, y + 5, 2, 2);
                }
                break;
            case DELTA:
                dc.setColor(YELLOW, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x - 5, y + 4], [x + 5, y + 4], [x, y - 5]]);
                break;
            case STAIRS:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(2);
                dc.drawLine(x - 5, y + 4, x - 2, y + 4);
                dc.drawLine(x - 2, y + 4, x - 2, y);
                dc.drawLine(x - 2, y, x + 1, y);
                dc.drawLine(x + 1, y, x + 1, y - 4);
                dc.drawLine(x + 1, y - 4, x + 5, y - 4);
                break;
            case MOUNTAIN:
                dc.setColor(GREEN, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x - 6, y + 4], [x - 1, y - 4], [x + 2, y + 1], [x + 3, y - 1], [x + 6, y + 4]]);
                break;
            case O2:
                dc.setColor(RED, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y + 2, 3);
                dc.fillPolygon([[x - 3, y + 1], [x + 3, y + 1], [x, y - 5]]);
                break;
            case GAUGE:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(x, y + 2, 5, Graphics.ARC_COUNTER_CLOCKWISE, 0, 180);
                dc.drawLine(x, y + 2, x + 3, y - 2);
                break;
            case HEART_REST:
                // Outline heart: resting rather than current heart rate.
                draw(dc, HEART, x, y, level, dim);
                dc.setColor(BLACK, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x - 2, y - 2, 1);
                dc.fillCircle(x + 2, y - 2, 1);
                dc.fillPolygon([[x - 3, y - 1], [x + 3, y - 1], [x, y + 3]]);
                break;
            case THERMO:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(x - 1, y - 5, 3, 7);
                dc.setColor(RED, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y + 3, 3);
                dc.fillRectangle(x, y - 2, 1, 4);
                break;
            case WIND:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(x - 5, y - 3, x + 3, y - 3);
                dc.drawLine(x - 5, y, x + 6, y);
                dc.drawLine(x - 5, y + 3, x + 2, y + 3);
                dc.drawLine(x + 3, y - 3, x + 4, y - 4);
                dc.drawLine(x + 2, y + 3, x + 3, y + 4);
                break;
            case HUMID:
                // Outline drop: humidity rather than chance of rain.
                draw(dc, DROP, x, y, level, dim);
                dc.setColor(BLACK, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y + 2, 1);
                dc.drawLine(x, y - 2, x, y + 1);
                break;
            case MOON:
                dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y, 5);
                dc.setColor(BLACK, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x + 3, y - 1, 4);
                break;
            default:
                break;
        }
    }

    // Icon width plus gap, for centring icon + text pairs.
    const SPACE = 13;
}
