function i = correlationSnapToPeak(y, i)
% The nearest local maximum of y from sample i, found by climbing uphill
% (used for manually added peaks).
i = min(max(round(i), 1), numel(y));
while true
    if i > 1 && y(i-1) > y(i)
        i = i - 1;
    elseif i < numel(y) && y(i+1) > y(i)
        i = i + 1;
    else
        return
    end
end
end
