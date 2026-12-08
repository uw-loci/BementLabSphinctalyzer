function pairs = correlationPairPeaks(timesA, timesB, window)
% Pair the peaks of two channels one to one: the closest pairs (in time)
% first, each peak used once, only pairs closer than window (s).
% pairs: indexA, indexB (into timesA/timesB, ordered by time in A), time
% (of the A peak), offset (time B - time A: positive when A leads), and
% offsetMean, offsetSD.
timesA = timesA(:)'; timesB = timesB(:)';
[ia, ib] = ndgrid(1:numel(timesA), 1:numel(timesB));
distance = abs(timesB(ib) - timesA(ia));
candidates = find(distance <= window);
[~, order] = sort(distance(candidates));
candidates = candidates(order);
usedA = false(size(timesA)); usedB = false(size(timesB));
indexA = []; indexB = [];
for c = candidates(:)'
    if ~usedA(ia(c)) && ~usedB(ib(c))
        usedA(ia(c)) = true; usedB(ib(c)) = true;
        indexA(end+1) = ia(c); %#ok<AGROW>
        indexB(end+1) = ib(c); %#ok<AGROW>
    end
end
[~, order] = sort(indexA);
indexA = indexA(order); indexB = indexB(order);
offset = timesB(indexB) - timesA(indexA);
pairs = struct('indexA', indexA, 'indexB', indexB, 'time', timesA(indexA), ...
    'offset', offset, 'offsetMean', mean(offset), 'offsetSD', std(offset));
if isempty(offset)
    pairs.offsetMean = NaN;
    pairs.offsetSD = NaN;
end
end
