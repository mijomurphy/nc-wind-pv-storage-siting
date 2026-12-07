function pv = default_pv_params(mount)
%DEFAULT_PV_PARAMS  PV plant assumptions. Check every value against the
%module data sheet you cite in the report.
if nargin < 1; mount = 'tracker'; end
pv.mount    = mount;      % 'tracker' (single-axis, N-S axis) or 'fixed'
pv.tilt     = 25;         % deg, fixed-tilt only (south facing)
pv.maxAngle = 60;         % deg, tracker rotation limit
pv.gamma    = -0.0029;    % 1/degC  Pmax temperature coefficient (n-type TOPCon module, e.g. Jinko Tiger Neo; check data sheet)
pv.dcac     = 1.34;       % DC/AC ratio (MWdc per MWac), NREL ATB 2024 utility PV
pv.dcLoss   = 0.14;       % DC system losses (PVWatts default 14%: soiling, mismatch, wiring, LID, availability...)
pv.invEff   = 0.96;       % inverter efficiency (PVWatts default)
pv.sapm_a   = -3.56;      % SAPM open-rack glass/polymer
pv.sapm_b   = -0.075;
pv.sapm_dT  = 3;
pv.acres_per_MWac = 6.5;  % land, single-axis tracking (fixed tilt ~5)
if strcmpi(mount, 'fixed'); pv.acres_per_MWac = 5.0; end
end
