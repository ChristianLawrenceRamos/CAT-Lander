function out = CAT_V34_Policy(action, varargin)
% CAT_V34_POLICY
% Frozen paired-study policies. Do not retune after the batch.

switch action
    case 'list'
        out = policyList();
    case 'build'
        out = buildP(varargin{1}, varargin{2}, varargin{3}, varargin{4});
    otherwise
        error('Unknown policy action.');
end

end

function policies = policyList()

policies = struct( ...
    'id', {'OF55', 'OF45', 'SCHED'}, ...
    'label', {'Constant O/F 5.5', 'Constant O/F 4.5', 'O/F 4.5 then 5.5 at 250 m'}, ...
    'of1', {5.5, 4.5, 4.5}, ...
    'of2', {5.5, 4.5, 5.5}, ...
    'switchAltitude_m', {NaN, NaN, 250});

end

function P = buildP(input, k, pol, thrustLoss)

P = CAT_RigidConfigure(CAT_Parameters());
P.failure.enabled = false;
P.engine.nominalHealth = 1;
P.rigid.failureEnabled = thrustLoss > 0;
P.rigid.failureAltitude = 400;
P.rigid.healthAfter = 1 - thrustLoss;
P.rigid.gimbalLimit = 8 * pi / 180;
prop = P.vehicle.wetMass - P.vehicle.dryMass;
Inv = CAT_V34_EngineTable('inventory', prop);
P.rigid.x0(1) = input.x0_m(k);
P.rigid.x0(2) = input.y0_m(k);
P.rigid.x0(3) = input.altitude_m(k);
P.rigid.x0(4) = input.vx0_mps(k);
P.rigid.x0(5) = input.vy0_mps(k);
P.rigid.x0(6) = input.vz0_mps(k);
P.rigid.x0(8) = input.pitch0_deg(k) * pi / 180;
P.rigid.x0(13) = P.vehicle.wetMass;
P.rigid.x0(16) = Inv.LOX_kg;
P.rigid.x0(17) = Inv.LH2_kg;
P.sim.dynamicsModel = 'rigid-v34';
P.sim.missionX0 = 8;
P.sim.missionY0 = 4;
P.case14.brakeFirst = false;
P.v34.active = true;
P.v34.of1 = pol.of1;
P.v34.of2 = pol.of2;
P.v34.switchAltitude_m = pol.switchAltitude_m;
P.v34.anchorThrust_N = 44500;
P.v34.LOX0_kg = Inv.LOX_kg;
P.v34.LH20_kg = Inv.LH2_kg;
P.v34.thrustLoss = thrustLoss;

end
