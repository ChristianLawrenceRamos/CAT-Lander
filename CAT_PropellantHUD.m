function H = CAT_PropellantHUD(parent)
% CAT_PROPELLANTHUD
% Compact total / LOX / LH2 bars at the bottom-left of the main viewport.
% All three bar fills share one common kg scale = nominal tank capacity
% (design 2,400 kg). Percent of starting load remains in the text.
% Saved LOX/LH2 histories fill the bars when the replay has them.
% Otherwise the split is an estimate and is labeled separately from
% the commanded O/F. Commanded O/F comes from the saved mixture series.

bg = [0.02 0.04 0.07];
secondary = [0.48 0.60 0.70];
primary = [0.88 0.94 0.98];
green = [0.30 0.90 0.55];
cyan = [0.25 0.85 0.95];
assumedOF = 5.5;

panel = uipanel(parent,'Units','normalized', ...
    'Position',[0.015 0.015 0.30 0.20], ...
    'BackgroundColor',bg,'ForegroundColor',cyan, ...
    'Title','PROPELLANT','FontWeight','bold','BorderType','line', ...
    'HighlightColor',[0.25 0.35 0.45]);

ax = axes('Parent',panel,'Units','normalized','Position',[0.04 0.05 0.92 0.90], ...
    'Color',bg,'XLim',[0 1],'YLim',[0 1],'Visible','off','HandleVisibility','off');
hold(ax,'on');

H.panel = panel;
H.ax = ax;
H.assumedOF = assumedOF;
H.totalLabel = text(ax,0.0,0.92,'TOTAL','Color',secondary,'FontSize',7,'FontWeight','bold');
H.fuelText = text(ax,1.0,0.92,'100%','Color',green,'FontSize',7, ...
    'FontWeight','bold','HorizontalAlignment','right');
rectangle(ax,'Position',[0.0 0.78 1.0 0.08],'FaceColor',[0.12 0.16 0.21],'EdgeColor','none');
H.fuelBar = rectangle(ax,'Position',[0.0 0.78 1.0 0.08],'FaceColor',green,'EdgeColor','none');

H.loxLabel = text(ax,0.0,0.62,'LOX','Color',secondary,'FontSize',7,'FontWeight','bold');
H.loxText = text(ax,1.0,0.62,'—','Color',secondary,'FontSize',7, ...
    'FontWeight','bold','HorizontalAlignment','right');
rectangle(ax,'Position',[0.0 0.48 1.0 0.08],'FaceColor',[0.12 0.16 0.21],'EdgeColor','none');
H.loxBar = rectangle(ax,'Position',[0.0 0.48 0.001 0.08], ...
    'FaceColor',[0.35 0.55 0.95],'EdgeColor','none');

H.lh2Label = text(ax,0.0,0.32,'LH2','Color',secondary,'FontSize',7,'FontWeight','bold');
H.lh2Text = text(ax,1.0,0.32,'—','Color',secondary,'FontSize',7, ...
    'FontWeight','bold','HorizontalAlignment','right');
rectangle(ax,'Position',[0.0 0.18 1.0 0.08],'FaceColor',[0.12 0.16 0.21],'EdgeColor','none');
H.lh2Bar = rectangle(ax,'Position',[0.0 0.18 0.001 0.08], ...
    'FaceColor',[0.95 0.55 0.40],'EdgeColor','none');

H.note = text(ax,0.0,0.01,['Commanded O/F —' newline ...
    'Tank split estimated at O/F 5.5 | bars = kg / 2400'], ...
    'Color',primary,'FontSize',6,'FontWeight','bold', ...
    'VerticalAlignment','bottom','Interpreter','none');

H.update = @updateBars;

    function updateBars(Q,P,initialFuel,capacityFraction,loadFraction,nominalCapacity)
        if nargin < 6 || isempty(nominalCapacity) || ~isfinite(nominalCapacity)
            nominalCapacity = 2400;
        end
        cap = max(nominalCapacity,eps);

        H.fuelText.String = sprintf('%.0f kg | %.0f%% load | %.0f%% cap', ...
            Q.fuel,100*loadFraction,100*capacityFraction);
        H.fuelBar.Position = [0.0 0.78 max(0.001,min(Q.fuel/cap,1)) 0.08];
        if capacityFraction < 0.15
            H.fuelBar.FaceColor = [1 0.35 0.3];
            H.fuelText.Color = [1 0.35 0.3];
        else
            H.fuelBar.FaceColor = green;
            H.fuelText.Color = green;
        end

        if isfield(Q,'hasSpecies') && Q.hasSpecies && isfinite(Q.LOX) && isfinite(Q.LH2)
            loxNow = Q.LOX;
            lh2Now = Q.LH2;
            lox0 = Q.lox0;
            lh2H0 = Q.lh20;
        else
            ratio = assumedOF;
            if isfield(Q,'splitOF') && isfinite(Q.splitOF)
                ratio = Q.splitOF;
            end
            loxNow = Q.fuel * ratio/(1+ratio);
            lh2Now = Q.fuel - loxNow;
            lox0 = initialFuel * ratio/(1+ratio);
            lh2H0 = initialFuel - lox0;
            if abs((loxNow+lh2Now)-Q.fuel) > 1e-6 || abs((lox0+lh2H0)-initialFuel) > 1e-6
                warning('CAT_PropellantHUD:OFSplit', ...
                    'Estimated LOX/LH2 split does not sum to stored propellant totals.');
            end
        end
        ofLabel = CAT_Replay('propellantNote', Q, cap);
        H.loxText.String = sprintf('%.0f kg | %.0f%% load',loxNow,100*loxNow/max(lox0,eps));
        H.lh2Text.String = sprintf('%.0f kg | %.0f%% load',lh2Now,100*lh2Now/max(lh2H0,eps));
        H.loxText.Color = primary;
        H.lh2Text.Color = primary;
        % Common capacity scale: LOX + LH2 bar widths = Total bar width.
        H.loxBar.Position = [0 0.48 max(0.001,min(loxNow/cap,1)) 0.08];
        H.lh2Bar.Position = [0 0.18 max(0.001,min(lh2Now/cap,1)) 0.08];
        H.note.String = ofLabel;
    end

end
