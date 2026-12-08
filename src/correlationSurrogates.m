function s = correlationSurrogates(x, y, maxLag, observedR, nSurrogates, method, seed)
% Significance of a cross-correlation peak: correlate x with surrogates of
% y that keep its values (circular shift) or its auto-correlation (phase
% randomization) but break the timing relative to x.
% s: band (2 x lags, the 2.5 and 97.5 percentiles of r at each lag), and
% p (share of surrogates whose largest r over all lags reaches observedR;
% taking the largest over all lags accounts for searching for the peak).
% The random numbers come from their own stream (seed), so results repeat
% and the global random state is not changed.
x = x(:); y = y(:); n = numel(y);
stream = RandStream('mt19937ar', 'Seed', seed);
nLags = 2*maxLag + 1;
rAll = zeros(nSurrogates, nLags);
for k = 1:nSurrogates
    switch lower(method)
        case 'circular'
            ySurrogate = circshift(y, randi(stream, n-1));
        case 'phase'
            ySurrogate = phaseRandomized(y, stream);
        otherwise
            error('Unknown surrogate method "%s".', method)
    end
    r = xcorr(ySurrogate, x, maxLag, 'coeff');   % same lag convention as correlationXcorr
    rAll(k,:) = r';
end
s = struct('band', prctile(rAll, [2.5 97.5], 1), ...
    'p', (1 + nnz(max(rAll, [], 2) >= observedR)) / (nSurrogates + 1), ...
    'nSurrogates', nSurrogates, 'method', lower(method));
end

function ySurrogate = phaseRandomized(y, stream)
% same amplitude spectrum, random phases
n = numel(y);
Y = fft(y - mean(y));
half = 2:floor((n+1)/2);
phases = exp(2i*pi*rand(stream, numel(half), 1));
Y(half) = Y(half) .* phases;
Y(n+2-half) = conj(Y(half));
ySurrogate = real(ifft(Y)) + mean(y);
end
