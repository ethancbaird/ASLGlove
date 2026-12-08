clc, clearvars

sensorData = readtable("sensor_data_20261119_120513_annotated.csv");


%% capacitance filtering
finger2Col.thumb = 'Stretch_cm_11';
finger2Col.finger2ab = 'Stretch_cm_9';
finger2Col.finger2fl = 'Stretch_cm_6';
finger2Col.finger3 = 'Stretch_cm_4';
finger2Col.finger4 = 'Stretch_cm_2';
finger2Col.finger5 = 'Stretch_cm_0';

plotFinger = finger2Col.thumb;

% create a butterworth filter
fs = 100; % sampling frequency (Hz)
fc = 4; % cutoff frequency (Hz)
Wn = fc / (fs / 2);
n = 5;
[b, a] = butter(n, Wn, 'low');

capacitanceData = sensorData(:,10:end-1);
[~, numC] = size(capacitanceData);
for i = 1:numC
    currCol = capacitanceData{:,i};
    currCol(currCol >= 20) = 20; % max value clipping
    currCol = filtfilt(b, a, currCol); % filtering
    capacitanceData{:,i} = currCol;
end

% identify transition points between null and a letter

t = [];
letterCol = sensorData.letter_classification;
for i = 1:length(letterCol(1:end-1, end))
    if strcmp(letterCol(i), 'null') && ~strcmp(letterCol(i+1), 'null')
        t = [t, sensorData.System_Time_s(i)]; %#ok<AGROW>
    end
    if strcmp(letterCol(i+1), 'null') && ~strcmp(letterCol(i), 'null')
        t = [t, sensorData.System_Time_s(i)]; %#ok<AGROW>
    end
end


figure("Name","Cap","NumberTitle","off")

hold on
% xregion(t(1:2:end), t(2:2:end), FaceAlpha=0.2, FaceColor="g")

% plot(sensorData.System_Time_s, sensorData.(finger2Col.finger2ab))
plot(sensorData.System_Time_s, capacitanceData.(plotFinger))

xlabel("time (s)")
ylabel("encoded capacitance")


%% IMU filtering

% create a butterworth filter (acceleration)
fs = 100; % sampling frequency (Hz)
fc = 4; % cutoff frequency (Hz)
Wn = fc / (fs / 2);
n = 5;
[b, a] = butter(n, Wn, 'low');

accelerationData = sensorData(:,4:6);
[~, numC] = size(accelerationData);
for i = 1:numC
    currCol = accelerationData{:,i};
    currCol = filtfilt(b, a, currCol);
    accelerationData{:,i} = currCol;
end

% create a butterworth filter (rotation)
fs = 100; % sampling frequency (Hz)
fc = 4; % cutoff frequency (Hz)
Wn = fc / (fs / 2);
n = 5;
[b, a] = butter(n, Wn, 'low');

rotationData = sensorData(:,7:9);
[~, numC] = size(rotationData);
for i = 1:numC
    currCol = rotationData{:,i};
    currCol = filtfilt(b, a, currCol);
    rotationData{:,i} = currCol;
end

figure("Name","Acc","NumberTitle","off")
hold on
% xregion(t(1:2:end), t(2:2:end), FaceAlpha=0.2, FaceColor="g")
plot(sensorData.System_Time_s, accelerationData.Accel_X)
plot(sensorData.System_Time_s, accelerationData.Accel_Y)
plot(sensorData.System_Time_s, accelerationData.Accel_Z)
legend("X", "Y", "Z")
xlabel("time (s)")
ylabel("m/s^2")

figure("Name","Gyro","NumberTitle","off")
hold on
% xregion(t(1:2:end), t(2:2:end), FaceAlpha=0.2, FaceColor="g")
plot(sensorData.System_Time_s, rotationData.Gyro_X)
plot(sensorData.System_Time_s, rotationData.Gyro_Y)
plot(sensorData.System_Time_s, rotationData.Gyro_Z)
legend("X", "Y", "Z")
xlabel("time (s)")
ylabel("dps")


