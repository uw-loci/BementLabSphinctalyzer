function series = correlationFeatureSeries(peakLocations, frameNumbers, timePerFrame, velocityStartStop, channelNames)
% Instantaneous velocity of each channel, as in the "Data over time" plot:
% (peak location at frame f - at frame f-1) / timePerFrame, for the steps
% inside the channel's velocity range [start stop]. A value is indexed by
% the frame that ends its step (f) and placed in time at the midpoint
% between the two frames, (f - 1.5) * timePerFrame from frame 1.
%   peakLocations: channels x frames (rows beyond the channels are ignored)
%   frameNumbers: frame number of each column
%   velocityStartStop: one [start stop] row per channel
% series: channelNames, frames (common grid), time (s), values (channels x
% frames, NaN outside a channel's range), validRange (channels x 2, in the
% frames that end a step: [start+1 stop]), timePerFrame.
nChannels = numel(channelNames);
frameNumbers = double(frameNumbers(:)');
frames = (min(frameNumbers)+1):max(frameNumbers);
values = nan(nChannels, numel(frames));
validRange = nan(nChannels, 2);
for ch = 1:nChannels
    range = velocityStartStop(min(ch, size(velocityStartStop,1)), :);
    stepEnds = (range(1)+1):range(2);
    for k = 1:numel(stepEnds)
        f = stepEnds(k);
        later = find(frameNumbers == f, 1);
        earlier = find(frameNumbers == f-1, 1);
        if ~isempty(later) && ~isempty(earlier)
            values(ch, frames == f) = (peakLocations(ch, later) - peakLocations(ch, earlier)) / timePerFrame;
        end
    end
    validRange(ch,:) = [range(1)+1 range(2)];
end
series = struct('channelNames', {cellstr(channelNames)}, 'frames', frames, ...
    'time', (frames - 1.5) * timePerFrame, 'values', values, ...
    'validRange', validRange, 'timePerFrame', timePerFrame);
end
