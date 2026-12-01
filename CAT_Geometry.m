
function L = CAT_Geometry(ax)
% CAT-LANDER V1.2
% AE 267 - Space Propulsion Systems
% Apollo-inspired lunar landing module
%
% Visualization geometry only.
% Dimensions are preliminary and not flight-validated.
%
% Coordinate convention:
% X, Y = horizontal axes
% Z = vertical axis
% Z = 0 corresponds to landing footpad contact.

%% 1. PARENT TRANSFORMATION

L.root = hgtransform('Parent',ax);

%% 2. MATERIAL COLORS

gold   = [0.78 0.60 0.23];
silver = [0.72 0.75 0.79];
dark   = [0.16 0.18 0.21];
black  = [0.06 0.07 0.09];
glass  = [0.10 0.27 0.39];
white  = [0.90 0.91 0.93];

%% 3. OCTAGONAL DESCENT STAGE

makeCylinder(L.root, ...
    [0 0 1.7], ...
    [0 0 3.5], ...
    2.1,2.1,gold,8);

% Upper and lower structural rings

makeCylinder(L.root, ...
    [0 0 1.65], ...
    [0 0 1.80], ...
    2.15,2.15,dark,8);

makeCylinder(L.root, ...
    [0 0 3.40], ...
    [0 0 3.55], ...
    2.15,2.15,silver,8);

%% 4. THERMAL INSULATION PANELS

for k = 0:7

    theta = k*pi/4 + pi/8;

    p1 = [1.96*cos(theta), ...
          1.96*sin(theta),1.8];

    p2 = [1.96*cos(theta), ...
          1.96*sin(theta),3.4];

    makeCylinder(L.root,p1,p2, ...
        0.025,0.025,[0.55 0.40 0.13],8);

end

%% 5. UPPER MODULE

makeCylinder(L.root, ...
    [0 0 3.55], ...
    [0 0 4.0], ...
    1.35,1.60,silver,8);

makeCylinder(L.root, ...
    [0 0 4.0], ...
    [0 0 5.5], ...
    1.60,1.45,silver,8);

makeCylinder(L.root, ...
    [0 0 5.5], ...
    [0 0 6.0], ...
    1.45,0.90,silver,8);

%% 6. FORWARD CABIN WINDOWS

for side = [-1 1]

    x = side*0.62;

    vertices = [
        x-0.43, -1.40, 4.75
        x+0.43, -1.40, 4.75
        x+0.32, -1.36, 5.40
        x-0.32, -1.36, 5.40
    ];

    patch( ...
        'Parent',L.root, ...
        'Vertices',vertices, ...
        'Faces',[1 2 3 4], ...
        'FaceColor',glass, ...
        'EdgeColor',dark, ...
        'LineWidth',2);

end

%% 7. CABIN HATCH

vertices = [
    -0.35 -1.51 3.95
     0.35 -1.51 3.95
     0.35 -1.51 4.65
    -0.35 -1.51 4.65
];

patch( ...
    'Parent',L.root, ...
    'Vertices',vertices, ...
    'Faces',[1 2 3 4], ...
    'FaceColor',silver, ...
    'EdgeColor',dark, ...
    'LineWidth',1.5);

%% 8. LANDING GEAR

for k = 0:3

    theta = k*pi/2 + pi/4;

    radial = [cos(theta),sin(theta),0];

    % Primary landing strut
    upper = 1.85*radial + [0 0 3.1];
    lower = 4.0*radial + [0 0 0.15];

    makeCylinder(L.root,upper,lower, ...
        0.10,0.10,silver,16);

    % Secondary support strut
    braceStart = 1.95*radial + [0 0 1.9];

    braceEnd = 3.0*radial + [0 0 1.55];

    makeCylinder(L.root,braceStart,braceEnd, ...
        0.065,0.065,silver,12);

    % Shock absorber
    shockStart = 3.55*radial + [0 0 0.75];

    makeCylinder(L.root,shockStart,lower, ...
        0.15,0.15,dark,16);

    % Footpad
    padBottom = 4.0*radial;
    padTop = padBottom + [0 0 0.15];

    makeCylinder(L.root,padBottom,padTop, ...
        0.50,0.35,silver,32);

end

%% 9. REPRESENTATIVE DESCENT ENGINE

% Single visual nozzle represents combined thrust.
% Physical engine count and nozzle sizing remain TBD.
% The nozzle transform is identity at zero gimbal,
% so the mesh is unchanged until a gimbal angle is applied.
% Rotation is about the nozzle mount at z = 1.65 m.

L.nozzle = hgtransform('Parent',L.root);
L.nozzlePivot = [0 0 1.65];

makeCylinder(L.nozzle, ...
    [0 0 1.65], ...
    [0 0 1.35], ...
    0.30,0.20,dark,24);

makeCylinder(L.nozzle, ...
    [0 0 1.35], ...
    [0 0 0.65], ...
    0.20,0.50,dark,32);

makeCylinder(L.nozzle, ...
    [0 0 0.65], ...
    [0 0 0.58], ...
    0.51,0.51,silver,32);

% Store nozzle exit position for later animation
L.nozzlePosition = [0 0 0.58];

%% 10. LADDER

for side = [-1 1]

    makeCylinder(L.root, ...
        [side*0.28 -2.02 0.6], ...
        [side*0.28 -2.02 3.7], ...
        0.035,0.035,silver,10);

end

for z = 0.75:0.25:3.6

    makeCylinder(L.root, ...
        [-0.28 -2.02 z], ...
        [ 0.28 -2.02 z], ...
        0.025,0.025,silver,10);

end

%% 11. ILLUSTRATIVE RCS CLUSTERS

for k = 0:3

    theta = k*pi/2;

    radial = [cos(theta),sin(theta),0];

    base = 1.45*radial + [0 0 4.4];
    tip = 1.85*radial + [0 0 4.4];

    makeCylinder(L.root,base,tip, ...
        0.18,0.18,dark,12);

    % Representative RCS nozzle
    makeCylinder(L.root,tip, ...
        tip+0.20*radial, ...
        0.07,0.12,black,16);

end

%% 12. COMMUNICATIONS ANTENNA

makeCylinder(L.root, ...
    [0.65 0.25 5.8], ...
    [0.65 0.25 6.6], ...
    0.035,0.035,silver,12);

makeCylinder(L.root, ...
    [0.65 0.25 6.6], ...
    [0.90 0.25 6.85], ...
    0.035,0.035,silver,12);

makeCylinder(L.root, ...
    [0.90 0.25 6.85], ...
    [1.02 0.25 6.97], ...
    0.12,0.42,white,32);

%% 13. GEOMETRY METADATA

L.height = 6.97;
L.footprintDiameter = 9.0;
L.contactHeight = 0;

end

%% LOCAL FUNCTION: GENERALIZED CYLINDER

function h = makeCylinder(parent,p1,p2,r1,r2,c,n)

p1 = p1(:);
p2 = p2(:);

d = p2-p1;
len = norm(d);

if len < eps
    h = [];
    return;
end

w = d/len;

if abs(dot(w,[0;0;1])) > 0.99
    reference = [1;0;0];
else
    reference = [0;0;1];
end

u = cross(w,reference);
u = u/norm(u);

v = cross(w,u);

theta = linspace(0,2*pi,n+1);

ring1 = p1 + r1*(u*cos(theta)+v*sin(theta));
ring2 = p2 + r2*(u*cos(theta)+v*sin(theta));

X = [ring1(1,:);ring2(1,:)];
Y = [ring1(2,:);ring2(2,:)];
Z = [ring1(3,:);ring2(3,:)];

h = surface( ...
    'Parent',parent, ...
    'XData',X, ...
    'YData',Y, ...
    'ZData',Z, ...
    'FaceColor',c, ...
    'EdgeColor','none', ...
    'FaceLighting','gouraud');

% End caps

patch( ...
    'Parent',parent, ...
    'XData',ring1(1,1:n), ...
    'YData',ring1(2,1:n), ...
    'ZData',ring1(3,1:n), ...
    'FaceColor',c, ...
    'EdgeColor','none');

patch( ...
    'Parent',parent, ...
    'XData',ring2(1,1:n), ...
    'YData',ring2(2,1:n), ...
    'ZData',ring2(3,1:n), ...
    'FaceColor',c, ...
    'EdgeColor','none');

end
