/// Money helpers that reproduce the JavaScript arithmetic of the v2 app.
library;

const double _epsilon = 2.220446049250313e-16;

/// JavaScript `Math.round`: halves round towards positive infinity.
double jsRound(double value) => (value + 0.5).floorToDouble();

/// Rounds to 2 decimals exactly like `Math.round((n + Number.EPSILON) * 100) / 100`.
double roundMoney(double value) => jsRound((value + _epsilon) * 100) / 100;

/// A finite number or 0, mirroring `safeAmount` in the TypeScript code.
double safeAmount(Object? value) =>
    value is num && value.isFinite ? value.toDouble() : 0;
