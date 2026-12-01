
function info = CAT_Export( ...
    fig,updateFrame,tStart,tEnd, ...
    outputPath,fps,videoSpeed)
% CAT_EXPORT V3.3
% Deterministic MP4 export with zero-frame protection.
% CAT-Lander | AE 267

%% 1. DEFAULTS

if nargin<6
    fps = 30;
end

if nargin<7
    videoSpeed = 1;
end

assert(fps>0);
assert(videoSpeed>0);
assert(tEnd>tStart);

info = struct( ...
    'ok',false, ...
    'framesWritten',0, ...
    'outputPath',outputPath, ...
    'resolution',[nan nan]);

%% 2. GENERATE VIDEO FRAME TIMES

frameStep = videoSpeed/fps;

frameTimes = tStart:frameStep:tEnd;

if frameTimes(end)<tEnd

    frameTimes(end+1) = tEnd;

end

frameCount = numel(frameTimes);
if frameCount < 1
    error('CAT_Export:NoFrames', ...
        'No video frame times were generated.');
end

%% 3. CONFIGURE VIDEO WRITER

writer = VideoWriter(outputPath,'MPEG-4');

writer.FrameRate = fps;

writer.Quality = 95;

open(writer);

cleanupWriter = onCleanup(@() safeClose(writer));

%% 4. DISPLAY EXPORT INFORMATION

fprintf('\n====================================\n');
fprintf(' CAT-LANDER MP4 EXPORT\n');
fprintf('====================================\n');

fprintf('Output: %s\n',outputPath);

fprintf('Frame rate: %.0f FPS\n',fps);

fprintf('Video speed: %.2fx\n',videoSpeed);

fprintf('Flight frames: %d\n',frameCount);

fprintf('Rendering video...\n\n');

exportClock = tic;

targetSize = [];
framesWritten = 0;
img = [];

%% 5. RENDER AND WRITE EACH FRAME

try

for k = 1:frameCount

    if ~isgraphics(fig)

        error('CAT_Export:WindowClosed', ...
            'Simulator window closed during export.');

    end

    updateFrame(frameTimes(k));

    drawnow;

    frame = getframe(fig);

    img = frame.cdata;

    if isempty(img) || size(img,1) < 2 || size(img,2) < 2
        error('CAT_Export:EmptyFrame', ...
            'getframe returned an empty image at frame %d.',k);
    end

    % MPEG-4 uses even image dimensions.

    if isempty(targetSize)

        targetSize = [ ...
            2*floor(size(img,1)/2), ...
            2*floor(size(img,2)/2)];

        if any(targetSize < 2)
            error('CAT_Export:BadSize', ...
                'Frame size too small for MPEG-4.');
        end

    end

    if size(img,1)<targetSize(1) || ...
       size(img,2)<targetSize(2)

        error('CAT_Export:SizeChanged', ...
            'Window dimensions changed during export.');

    end

    img = img( ...
        1:targetSize(1), ...
        1:targetSize(2),:);

    writeVideo(writer,img);
    framesWritten = framesWritten + 1;

    if k==1 || mod(k,30)==0 || k==frameCount

        progress = 100*k/frameCount;

        elapsed = toc(exportClock);

        estimatedRemaining = ...
            elapsed/k*(frameCount-k);

        fprintf([ ...
            'Frame %d/%d | %.1f%% | ' ...
            'ETA %.1f s\n'], ...
            k,frameCount,progress, ...
            estimatedRemaining);

    end

end

%% 6. HOLD FINAL TOUCHDOWN FRAME

endHold = 3;

holdFrames = round(endHold*fps);

for k = 1:holdFrames

    writeVideo(writer,img);
    framesWritten = framesWritten + 1;

end

catch ME

    clear cleanupWriter
    if isfile(outputPath)
        try
            delete(outputPath);
        catch
        end
    end
    rethrow(ME);

end

%% 7. FINALIZE VIDEO

clear cleanupWriter

if framesWritten < 1
    if isfile(outputPath)
        try
            delete(outputPath);
        catch
        end
    end
    error('CAT_Export:ZeroFrames', ...
        'No video frames were written. Incomplete file removed.');
end

info.ok = true;
info.framesWritten = framesWritten;
info.outputPath = outputPath;
info.resolution = [targetSize(2) targetSize(1)];

fprintf('\n====================================\n');
fprintf(' MP4 EXPORT COMPLETE\n');
fprintf('====================================\n');

fprintf('File: %s\n',outputPath);

fprintf('Resolution: %d x %d\n', ...
    targetSize(2),targetSize(1));

fprintf('Frames written: %d\n',framesWritten);

fprintf('Video duration: %.2f s\n', ...
    framesWritten/fps);

fprintf('Rendering time: %.2f s\n', ...
    toc(exportClock));

fprintf('====================================\n');

end

function safeClose(writer)

try
    close(writer);
catch
end

end
