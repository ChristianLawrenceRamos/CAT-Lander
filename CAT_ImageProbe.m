function probe = CAT_ImageProbe(file)
% CAT_IMAGEPROBE
% Count lander-colored pixels in an exported frame.
% A file that exists is not treated as a visible vehicle.

img = imread(file);
red = double(img(:,:,1));
green = double(img(:,:,2));
blue = double(img(:,:,3));
gold = red > 145 & green > 80 & green < 220 & ...
    blue < 140 & red > blue+25;
plume = blue > 150 & blue > red+20 & green > 80;
probe.gold = nnz(gold);
probe.plume = nnz(plume);
probe.rows = size(img,1);
probe.cols = size(img,2);
probe.vehicleLikely = probe.gold >= 12 || ...
    (probe.gold >= 6 && probe.plume >= 8);

end
