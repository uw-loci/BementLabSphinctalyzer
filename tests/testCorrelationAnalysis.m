classdef testCorrelationAnalysis < matlab.unittest.TestCase
    % The computation functions of the auto- and cross-correlation analysis
    % of the instantaneous velocity (correlationAnalyze and the functions it
    % calls), on synthetic signals like the lab's data: about 50 frames
    % 6 s apart, 7-8 cycles of a non-sinusoidal oscillation (period 40 s,
    % drifting +-5%) with varying peak heights and noise; channel B lags A
    % by 9 s.

    properties (Constant)
        Period = 40
        Delay = 9
    end

    methods (TestClassSetup)
        function addSource(testCase)
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(fileparts(mfilename('fullpath')),'..','src')));
        end
    end

    methods (Test)
        function featureSeriesMatchesDataOverTimePlot(testCase)
            % velocity = (peak location at f - at f-1) / timePerFrame, for the
            % steps inside each channel's velocity range, placed at midpoints
            frames = 1:50;
            peakLocations = [30 - 0.2*frames; 28 - 0.1*frames + sin(frames)];
            series = correlationFeatureSeries(peakLocations, frames, 6, [16 45; 18 48], {'ch1','ch2'});
            testCase.verifyEqual(series.validRange, [17 45; 19 48]);
            testCase.verifyEqual(series.values(1, series.frames == 20), (peakLocations(1,20) - peakLocations(1,19)) / 6, 'AbsTol', 1e-12);
            testCase.verifyTrue(isnan(series.values(1, series.frames == 16)), 'Outside the velocity range');
            testCase.verifyTrue(isnan(series.values(2, series.frames == 49)), 'Outside the velocity range');
            testCase.verifyEqual(series.time(series.frames == 20), 18.5 * 6, 'AbsTol', 1e-12, 'Midpoint between frames 19 and 20');
            % default segment: [later start + 1, earlier end]
            params = correlationParameters();
            params.surrogates = 0;
            results = correlationAnalyze(series, params);
            testCase.verifyEqual(results.segment, [19 45]);
        end

        function periodAndOffsetOfSyntheticSignals(testCase)
            params = correlationParameters();
            params.surrogates = 0;
            for seed = 1:8
                results = correlationAnalyze(synthetic(seed, testCase.Period, testCase.Delay, true), params);
                label = sprintf('seed %d', seed);
                for k = 1:2
                    testCase.verifyEqual(results.channel(k).peaks.periodMean, testCase.Period, 'AbsTol', 6, ['peak period, ' label]);
                    testCase.verifyEqual(results.channel(k).auto.period, testCase.Period, 'AbsTol', 3, ['auto-correlation period, ' label]);
                    testCase.verifyEqual(results.channel(k).spectrum.dominantPeriod, testCase.Period, 'AbsTol', 4, ['spectral period, ' label]);
                end
                testCase.verifyEqual(results.pairs.offsetMean, testCase.Delay, 'AbsTol', 2, ['paired offset, ' label]);
                testCase.verifyEqual(results.cross.peakLag, testCase.Delay, 'AbsTol', 2, ['cross-correlation lag, ' label]);
                testCase.verifyGreaterThanOrEqual(numel(results.pairs.offset), 6, ['paired cycles, ' label]);
            end
        end

        function dominantPeriodIgnoresSlowDrift(testCase)
            % a strong drift over the whole segment, not detrended, is not taken
            % for the rhythm: only periods that fit twice in the segment count
            series = synthetic(1, testCase.Period, testCase.Delay, true);
            series.values(1,:) = series.values(1,:) + 3*sin(2*pi*series.time/(1.2*range(series.time)));
            params = correlationParameters();
            params.surrogates = 0;
            params.detrendMethod = 'none';
            results = correlationAnalyze(series, params);
            testCase.verifyEqual(results.channel(1).spectrum.dominantPeriod, testCase.Period, 'AbsTol', 4);
        end

        function regularityAndCorrelationTime(testCase)
            % r at the first auto-correlation peak, corrected for the
            % overlap: ~1 for a perfect rhythm, lower with noise, low for
            % noise alone; the correlation time of a rhythm is ~0.19 period
            n = 49; dt = 6; t = (0:n-1)*dt;
            s = RandStream('mt19937ar','Seed',1);
            pure = correlationXcorr(sin(2*pi*t/40), [], 24, dt);
            noisy = correlationXcorr(sin(2*pi*t/40) + 0.5*randn(s,1,n), [], 24, dt);
            noise = correlationXcorr(randn(s,1,n), [], 24, dt);
            testCase.verifyEqual(pure.periodR, 1, 'AbsTol', 0.05, 'A perfect rhythm');
            testCase.verifyLessThan(noisy.periodR, pure.periodR - 0.1, 'Noise lowers it');
            testCase.verifyGreaterThan(noisy.periodR, noise.periodR + 0.2, 'A noisy rhythm stays above noise alone');
            testCase.verifyEqual(pure.decayTime, acos(exp(-1))/(2*pi)*40, 'AbsTol', 1, 'Correlation time ~0.19 x period');
            % and correlationAnalyze passes it on for each channel
            series = synthetic(1, testCase.Period, testCase.Delay, true);
            params = correlationParameters();
            params.surrogates = 0;
            results = correlationAnalyze(series, params);
            testCase.verifyGreaterThan(results.channel(1).auto.periodR, 0.5);
        end

        function offsetSignFollowsChannelOrder(testCase)
            params = correlationParameters();
            params.surrogates = 0;
            series = synthetic(1, testCase.Period, testCase.Delay, true);
            params.channels = [2 1];   % B first: A leads, so the offset is negative
            results = correlationAnalyze(series, params);
            testCase.verifyLessThan(results.pairs.offsetMean, 0);
            testCase.verifyLessThan(results.cross.peakLag, 0);
            testCase.verifySubstring(strjoin(results.notes, ' '), 'positive when B leads');
        end

        function pairingIsOneToOne(testCase)
            pairs = correlationPairPeaks([0 40 80 120], [10 12 50 200], 20);
            testCase.verifyEqual(pairs.indexA, [1 2]);
            testCase.verifyEqual(pairs.indexB, [1 3], 'Each B peak is used once; 12 is left without a partner');
            testCase.verifyEqual(pairs.offset, [10 10]);
        end

        function significanceSeparatesCoupledFromIndependent(testCase)
            params = correlationParameters();   % phase randomization, 1000 surrogates
            for seed = 1:4
                coupled = correlationAnalyze(synthetic(seed, testCase.Period, testCase.Delay, true), params);
                independent = correlationAnalyze(synthetic(seed, testCase.Period, testCase.Delay, false), params);
                testCase.verifyLessThan(coupled.significance.p, 0.05, sprintf('coupled, seed %d', seed));
                testCase.verifyGreaterThan(independent.significance.p, 0.05, sprintf('independent, seed %d', seed));
            end
            % the same seed gives the same result; the global random state is untouched
            first = correlationAnalyze(synthetic(1, testCase.Period, testCase.Delay, true), params);
            rng(7); expected = rand;
            rng(7);
            again = correlationAnalyze(synthetic(1, testCase.Period, testCase.Delay, true), params);
            testCase.verifyEqual(rand, expected, 'correlationAnalyze should not change the global random numbers');
            testCase.verifyEqual(again.significance.p, first.significance.p);
            testCase.verifyEqual(again.significance.band, first.significance.band);
        end

        function missingValues(testCase)
            params = correlationParameters();
            params.surrogates = 0;
            series = synthetic(1, testCase.Period, testCase.Delay, true);
            series.values(1, 20:21) = NaN;   % a 2-frame gap is filled
            results = correlationAnalyze(series, params);
            testCase.verifyEqual(results.channel(1).filled, 2);
            testCase.verifySubstring(strjoin(results.warnings, ' '), 'filled by linear interpolation');
            series.values(1, 20:24) = NaN;   % a longer gap is not
            results = correlationAnalyze(series, params);
            testCase.verifySubstring(strjoin(results.warnings, ' '), 'narrow the segment');
            testCase.verifyEmpty(results.channel(1).peaks);
        end

        function shortSegmentsAndFewPeaks(testCase)
            params = correlationParameters();
            params.surrogates = 0;
            series = synthetic(1, testCase.Period, testCase.Delay, true);
            params.segment = [10 13];
            results = correlationAnalyze(series, params);
            testCase.verifySubstring(strjoin(results.warnings, ' '), 'too short');
            testCase.verifyEmpty(results.channel);
            params.segment = [10 20];   % about 1.5 cycles
            results = correlationAnalyze(series, params);
            testCase.verifySubstring(strjoin(results.warnings, ' '), 'unreliable');
            % the segment cannot extend beyond the channels' ranges
            params.segment = [1 100];
            results = correlationAnalyze(series, params);
            testCase.verifyEqual(results.segment, results.defaultSegment);
        end

        function oneTwoAndThreeChannels(testCase)
            params = correlationParameters();
            params.surrogates = 0;
            series = synthetic(2, testCase.Period, testCase.Delay, true);
            params.channels = 1;
            one = correlationAnalyze(series, params);
            testCase.verifyFalse(isfield(one, 'pairs'), 'One channel: auto-correlation only');
            testCase.verifyEqual(one.channel(1).auto.period, testCase.Period, 'AbsTol', 3);
            % a third channel: any two can be analyzed, not all three
            series.channelNames{3} = 'C';
            series.values(3,:) = series.values(2,:);
            series.validRange(3,:) = series.validRange(2,:);
            params.channels = [1 3];
            pair = correlationAnalyze(series, params);
            testCase.verifyEqual(pair.pairs.offsetMean, testCase.Delay, 'AbsTol', 2);
            params.channels = [1 2 3];
            testCase.verifyError(@() correlationAnalyze(series, params), ?MException);
        end

        function manualPeakEdits(testCase)
            params = correlationParameters();
            params.surrogates = 0;
            series = synthetic(1, testCase.Period, testCase.Delay, true);
            auto = correlationAnalyze(series, params);
            first = auto.channel(1).peaks.index(1);
            edits = [struct('added', [], 'removed', first), struct('added', [], 'removed', [])];
            edited = correlationAnalyze(series, params, edits);
            testCase.verifyEqual(numel(edited.channel(1).peaks.index), numel(auto.channel(1).peaks.index) - 1);
            % an added peak snaps to the nearest local maximum (here: back to the removed one)
            edits(1).added = first + 1;
            edited = correlationAnalyze(series, params, edits);
            testCase.verifyEqual(edited.channel(1).peaks.index, auto.channel(1).peaks.index);
        end
    end
end

function series = synthetic(seed, period, delay, coupled)
% velocity-like series of two channels, B lagging A by delay (s), or B
% unrelated noise when not coupled
s = RandStream('mt19937ar','Seed',seed);
dt = 6; n = 50; t = (0:n-1)*dt;
fine = linspace(-60, n*dt+60, 4000);
phase = 2*pi*cumtrapz(fine, (1/period) * (1 + 0.05*sin(2*pi*fine/310)));
shape = @(p) sin(p) + 0.4*sin(2*p + 0.6);
knots = linspace(-60, n*dt+60, 14);
a = interp1(knots, 0.7+0.6*rand(s,1,14), t) .* shape(interp1(fine, phase, t)) + 0.1*randn(s,1,n);
if coupled
    b = interp1(knots, 0.7+0.6*rand(s,1,14), t) .* shape(interp1(fine, phase, t - delay)) + 0.1*randn(s,1,n);
else
    b = randn(s,1,n);
end
series = struct('channelNames', {{'A','B'}}, 'frames', 2:51, 'time', t, ...
    'values', [a; b] - 0.3, 'validRange', [2 51; 2 51], 'timePerFrame', dt);
end
