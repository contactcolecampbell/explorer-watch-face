import Toybox.Lang;
import Toybox.Test;

// Proves the unit-test pipeline works (`./build.sh test`).
(:test)
function smokeTest(logger as Test.Logger) as Boolean {
    return 1 + 1 == 2;
}
