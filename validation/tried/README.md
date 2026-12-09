# Tried and not used

- `fit_rsep_soc.py`: Rsep as a function of SOC. It fits constant-current DFN runs better at 2-3C and slightly worse below. No replay on the designed dynamic profiles is kept.
- `spm_cell_two_layer.m` + `fit_two_layer.py`: the anode split into a separator-side layer and a collector-side layer. Over the Rint scan the anode RMSE vs the DFN went 15.5 -> 15.4 mV, which is not worth a 50 % slower model.
Both are kept so the reasoning can be checked. The final model is the single-particle model with a conservative Rsep (see `../README.md`).
