function CAT_V33_PackReview()
% Build CAT_V33_ChatGPT_Review folder + zip (lightweight).

root = fileparts(mfilename('fullpath'));
pkg = fullfile(root,'CAT_V33_ChatGPT_Review');
if isfolder(pkg)
    rmdir(pkg,'s');
end
subs = {'00_Index','01_Documentation','02_Verification','03_Numerical_Results', ...
    '04_Presentation_Assets','05_Screenshots','06_Source_Review', ...
    '07_Experimental_Cases','08_DNR_Integration'};
for k = 1:numel(subs)
    mkdir(fullfile(pkg,subs{k}));
end

docs = { ...
    'CAT_V33_PROGRESS.md','CAT_V33_FINAL_REPORT.md','CAT_V33_ENVIRONMENT_AUDIT.md', ...
    'CAT_V33_RUBRIC_AUDIT.md','CAT_V33_MANUAL_TEST_CHECKLIST.md','CAT_V33_OUTPUT_INDEX.md', ...
    'CAT_V33_VIDEO_PLAN.md','CAT_CHATGPT_HANDOFF.md','CAT_ASSUMPTIONS.md', ...
    'CAT_VERIFICATION_MATRIX.md','CAT_PRESENTATION_PLAN.md','CAT_REPORT_RESULTS_DRAFT.md'};
for k = 1:numel(docs)
    if isfile(fullfile(root,docs{k}))
        copyfile(fullfile(root,docs{k}),fullfile(pkg,'01_Documentation',docs{k}));
    end
end
copyfile(fullfile(root,'CAT_V33_DNR_INTEGRATION_PROPOSAL.md'), ...
    fullfile(pkg,'08_DNR_Integration','CAT_V33_DNR_INTEGRATION_PROPOSAL.md'));

audit = fullfile(root,'Results','V33_Audit');
if isfolder(audit)
    copyfile(fullfile(audit,'*.csv'),fullfile(pkg,'02_Verification'));
    pngs = dir(fullfile(audit,'*.png'));
    for k = 1:numel(pngs)
        copyfile(fullfile(audit,pngs(k).name),fullfile(pkg,'02_Verification',pngs(k).name));
    end
end
if isfile(fullfile(root,'CAT_FINAL_RESULTS_MATRIX.csv'))
    copyfile(fullfile(root,'CAT_FINAL_RESULTS_MATRIX.csv'), ...
        fullfile(pkg,'03_Numerical_Results','CAT_FINAL_RESULTS_MATRIX.csv'));
end
if isfile(fullfile(root,'Results','V33_Recovered','CAT_V33_Recovery_Compare.csv'))
    copyfile(fullfile(root,'Results','V33_Recovered','CAT_V33_Recovery_Compare.csv'), ...
        fullfile(pkg,'03_Numerical_Results','CAT_V33_Recovery_Compare.csv'));
end

assets = fullfile(root,'Results','V33_SlideAssets');
if isfolder(assets)
    copyfile(fullfile(assets,'ASSET_MANIFEST.md'),fullfile(pkg,'04_Presentation_Assets'));
    copyfile(fullfile(assets,'ASSET_MANIFEST.csv'),fullfile(pkg,'04_Presentation_Assets'));
    % PNGs into screenshots/assets; skip large MP4 in light ZIP
    png = dir(fullfile(assets,'*.png'));
    for k = 1:numel(png)
        copyfile(fullfile(assets,png(k).name), ...
            fullfile(pkg,'05_Screenshots',png(k).name));
        copyfile(fullfile(assets,png(k).name), ...
            fullfile(pkg,'04_Presentation_Assets',png(k).name));
    end
end

srcs = {'CAT_Animation.m','CAT_Export.m','CAT_Replay.m','CAT_ScenarioRegistry.m', ...
    'CAT_TelemetryApply.m','CAT_Launch.m','CAT_CustomLab.m','CAT_Camera.m'};
for k = 1:numel(srcs)
    copyfile(fullfile(root,srcs{k}),fullfile(pkg,'06_Source_Review',srcs{k}));
end
if isfile(fullfile(root,'Results','V33_Experimental','Case11','CAT_Case11_NOTES.md'))
    copyfile(fullfile(root,'Results','V33_Experimental','Case11','CAT_Case11_NOTES.md'), ...
        fullfile(pkg,'07_Experimental_Cases','CAT_Case11_NOTES.md'));
end

fid = fopen(fullfile(pkg,'00_Index','REVIEW_INDEX.md'),'w');
fprintf(fid,'# CAT_V33_ChatGPT_Review Index\n\n');
fprintf(fid,'Lightweight package for ChatGPT review. Media MP4s are in CAT_V33_Presentation_Media.zip if created.\n\n');
fprintf(fid,'| Folder | Contents |\n|---|---|\n');
fprintf(fid,'| 01_Documentation | Progress, final report, audits, checklists |\n');
fprintf(fid,'| 02_Verification | CSV verify / requirements / reconcile / hashes |\n');
fprintf(fid,'| 03_Numerical_Results | FINAL matrix + recovery compare |\n');
fprintf(fid,'| 04_Presentation_Assets | Manifest + PNG assets |\n');
fprintf(fid,'| 05_Screenshots | Same PNGs for quick viewing |\n');
fprintf(fid,'| 06_Source_Review | Key changed .m files |\n');
fprintf(fid,'| 07_Experimental_Cases | Case 11 notes if present |\n');
fprintf(fid,'| 08_DNR_Integration | Future OS proposal |\n');
fclose(fid);

zipLight = fullfile(root,'CAT_V33_ChatGPT_Review.zip');
if isfile(zipLight), delete(zipLight); end
zip(zipLight,pkg);

% Media zip with MP4 only
mediaDir = fullfile(root,'CAT_V33_Presentation_Media');
if isfolder(mediaDir), rmdir(mediaDir,'s'); end
mkdir(mediaDir);
mp4 = dir(fullfile(assets,'*.mp4'));
for k = 1:numel(mp4)
    copyfile(fullfile(assets,mp4(k).name),fullfile(mediaDir,mp4(k).name));
end
fid = fopen(fullfile(mediaDir,'MEDIA_INDEX.md'),'w');
fprintf(fid,'# Presentation media\n\nCompanion to CAT_V33_ChatGPT_Review.zip\n');
fclose(fid);
zipMedia = fullfile(root,'CAT_V33_Presentation_Media.zip');
if isfile(zipMedia), delete(zipMedia); end
if ~isempty(mp4)
    zip(zipMedia,mediaDir);
end

fprintf('Packed %s\n',zipLight);
if isfile(zipMedia)
    fprintf('Packed %s\n',zipMedia);
end

end
