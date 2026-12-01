
function CAT_Geometry_Details(L)
% CAT-LANDER V1.2
% Apollo-inspired visual enhancements
% Visualization only - no changes to flight dynamics

root = L.root;

%% 1. MATERIAL COLORS

silver = [0.72 0.75 0.79];
dark   = [0.12 0.13 0.15];
black  = [0.05 0.06 0.07];
gold   = [0.85 0.65 0.25];
white  = [0.90 0.91 0.93];

%% 2. DESCENT STAGE INSULATION PANELS

goldShades = [
    0.80 0.59 0.19
    0.90 0.70 0.30
    0.69 0.48 0.14
    0.85 0.64 0.22
];

for k = 0:7

    theta1 = k*pi/4 + pi/2;
    theta2 = theta1 + pi/4;

    p1 = 2.11*[cos(theta1),sin(theta1)];
    p2 = 2.11*[cos(theta2),sin(theta2)];

    for j = 0:2

        a = j/3;
        b = (j+1)/3;

        q1 = (1-a)*p1 + a*p2;
        q2 = (1-b)*p1 + b*p2;

        for n = 0:3

            z1 = 1.82 + n*0.39;
            z2 = z1 + 0.37;

            vertices = [
                q1 z1
                q2 z1
                q2 z2
                q1 z2
            ];

            colorIndex = mod(k+j+n,4)+1;

            patch( ...
                'Parent',root, ...
                'Vertices',vertices, ...
                'Faces',[1 2 3 4], ...
                'FaceColor',goldShades(colorIndex,:), ...
                'EdgeColor',[0.45 0.32 0.10], ...
                'LineWidth',0.4);

        end
    end
end

%% 3. LANDING GEAR REINFORCEMENT

for k = 0:3

    theta = k*pi/2 + pi/4;

    radial = [cos(theta),sin(theta),0];
    tangent = [-sin(theta),cos(theta),0];

    joint = 3.1*radial + [0 0 1.38];

    for side = [-1 1]

        attachment = ...
            1.65*radial + ...
            side*0.65*tangent + ...
            [0 0 2.10];

        makeRod(root,attachment,joint, ...
            0.055,silver);

    end

    % Landing contact probe
    probeStart = 4.0*radial + [0 0 0.20];
    probeEnd = 4.35*radial + [0 0 0.06];

    makeRod(root,probeStart,probeEnd, ...
        0.018,dark);

end

%% 4. UPPER MODULE EQUIPMENT BOXES

makeBox(root, ...
    [1.35 0.25 4.65], ...
    [0.55 0.85 0.90],silver);

makeBox(root, ...
    [-1.35 0.25 4.65], ...
    [0.55 0.85 0.90],silver);

makeBox(root, ...
    [0 1.35 4.70], ...
    [1.30 0.65 0.95],dark);

%% 5. THERMAL PANELS

makeBox(root, ...
    [0.85 1.50 4.40], ...
    [0.45 0.20 0.70],gold);

makeBox(root, ...
    [-0.85 1.50 4.40], ...
    [0.45 0.20 0.70],gold);

%% 6. ADDITIONAL ANTENNAS

makeRod(root, ...
    [-0.65 0.30 5.70], ...
    [-0.85 0.30 6.45], ...
    0.025,silver);

makeRod(root, ...
    [-0.85 0.30 6.45], ...
    [-1.10 0.30 6.65], ...
    0.015,white);

%% 7. SPACECRAFT IDENTIFICATION

text( ...
    'Parent',root, ...
    'Position',[0 -1.99 2.70], ...
    'String','CAT-01', ...
    'Color',black, ...
    'FontSize',12, ...
    'FontWeight','bold', ...
    'HorizontalAlignment','center', ...
    'BackgroundColor',white, ...
    'Margin',2);

fprintf('Apollo-inspired geometry details added.\n');

end

%% LOCAL FUNCTION: STRUCTURAL ROD

function makeRod(parent,p1,p2,r,c)

p1 = p1(:);
p2 = p2(:);

w = p2-p1;
w = w/norm(w);

reference = [0;0;1];

if abs(dot(w,reference)) > 0.99
    reference = [1;0;0];
end

u = cross(w,reference);
u = u/norm(u);

v = cross(w,u);

theta = linspace(0,2*pi,17);

ring1 = p1+r*(u*cos(theta)+v*sin(theta));
ring2 = p2+r*(u*cos(theta)+v*sin(theta));

surface( ...
    'Parent',parent, ...
    'XData',[ring1(1,:);ring2(1,:)], ...
    'YData',[ring1(2,:);ring2(2,:)], ...
    'ZData',[ring1(3,:);ring2(3,:)], ...
    'FaceColor',c, ...
    'EdgeColor','none', ...
    'FaceLighting','gouraud');

end

%% LOCAL FUNCTION: EQUIPMENT BOX

function makeBox(parent,center,dimensions,c)

x = dimensions(1)/2;
y = dimensions(2)/2;
z = dimensions(3)/2;

V = [
    -x -y -z
     x -y -z
     x  y -z
    -x  y -z
    -x -y  z
     x -y  z
     x  y  z
    -x  y  z
];

V = V+center;

F = [
    1 4 3 2
    5 6 7 8
    1 2 6 5
    2 3 7 6
    3 4 8 7
    4 1 5 8
];

patch( ...
    'Parent',parent, ...
    'Vertices',V, ...
    'Faces',F, ...
    'FaceColor',c, ...
    'EdgeColor',[0.22 0.24 0.27], ...
    'LineWidth',0.5, ...
    'FaceLighting','flat');

end
