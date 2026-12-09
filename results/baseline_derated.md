# A fixed table without an estimator, slowed until no cell plates

Computed with GNU Octave.

The AI's six-stage table for that temperature, every current multiplied by one factor. The charger counts coulombs and has a 4.2 V limit; it has no plating feedback.

| Table and coolant | Factor chosen on | Factor | Charge time [min] | Plating on cells 1-40 | Plating on cells 41-80 |
|---|---|---|---|---|---|
| 25 degC table at 25 degC | cells 1-40 | 0.76 | 69.1 | 0 of 40 | 2 of 40 |
| 25 degC table at 25 degC | cells 1-80 | 0.65 | 80.8 | 0 of 40 | 0 of 40 |
| 10 degC table at 10 degC | cells 1-40 | 0.81 | 112.5 | 0 of 40 | 2 of 40 |
| 10 degC table at 10 degC | cells 1-80 | 0.73 | 124.9 | 0 of 40 | 0 of 40 |
| 25 degC table at 10 degC | (as at 25 degC) | 0.76 | 69.1 | 39 of 40 | 40 of 40 |
| 25 degC table at 10 degC | (as at 25 degC) | 0.65 | 80.8 | 33 of 40 | 26 of 40 |
