function annotate_glove_data(dataCSV)
    % ANNOTATE_GLOVE_DATA Interactive script to annotate sensor data windows with letters (a-z) or null.
    %
    % Usage: Run this script and follow the on-screen instructions.
    % - Click and drag on the timeline axes to select a time range.
    % - Press 'a' through 'z' to assign that letter to the selected window.
    % - Press '1' to assign 'null'.
    % - Press '2' to undo the last assignment.
    % - Press '3' to save the annotated CSV file.
    % - Press '4' to clear all annotations and start over.

    %% Load Data
    folderPath = pwd; 
    
    csvFiles = dir(fullfile(folderPath, '*.csv'));
    if isempty(csvFiles)
        error('No CSV files found in the current directory. Please place a sensor data CSV file here.');
    end
    
    targetFile = fullfile(folderPath, dataCSV);
    
    try
        sensorData = readtable(targetFile);
    catch ME
        error('Error reading CSV file: %s', ME.message);
    end
    
    % Check if required time column exists
    timeCol = 'System_Time_s';
    if ~ismember(timeCol, sensorData.Properties.VariableNames)
        numCols = varfun(@isnumeric, sensorData, 'OutputFormat', 'uniform');
        firstNumIdx = find(numCols, 1);
        if isempty(firstNumIdx)
            error('No numeric columns found for time.');
        end
        timeCol = sensorData.Properties.VariableNames{firstNumIdx};
    end

    % TODO: clean data
    
    t_data = sensorData.(timeCol);
    if ~isnumeric(t_data) || ~iscolumn(t_data)
        error('Time column is not numeric or not a column vector.');
    end

    %% Initialize Annotation State
    numPoints = height(sensorData);
    annotations = struct('start', {}, 'stop', {}, 'label', {}); 
    finalLabels = repmat("null", numPoints, 1);
    lastRect = [];
    isDrawing = false;
    startPos = [];
    tempRect = [];

    %% Setup Figure and Plots
    fig = figure('Name', 'Sensor Data Annotation Tool', ...
                 'NumberTitle', 'off', ...
                 'WindowState', 'maximized', ...
                 'KeyPressFcn', @keyPressCallback, ...
                 'WindowButtonUpFcn', @finishDraw);
             
    t = tiledlayout(1, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
    hAxes = nexttile(t);
    hold(hAxes, 'on');
    
    % Check and plot available sensor channels
    hasAccelX = ismember('Accel_X', sensorData.Properties.VariableNames);
    hasAccelY = ismember('Accel_Y', sensorData.Properties.VariableNames);
    hasAccelZ = ismember('Accel_Z', sensorData.Properties.VariableNames);
    
    if hasAccelX, plot(hAxes, t_data, sensorData.Accel_X, 'LineWidth', 1.2, 'DisplayName', 'Accel X'); end
    if hasAccelY, plot(hAxes, t_data, sensorData.Accel_Y, 'LineWidth', 1.2, 'DisplayName', 'Accel Y'); end
    if hasAccelZ, plot(hAxes, t_data, sensorData.Accel_Z, 'LineWidth', 1.2, 'DisplayName', 'Accel Z'); end
    
    capCol = '';
    if ismember('Stretch_cm_4', sensorData.Properties.VariableNames)
        capCol = 'Stretch_cm_4';
    elseif ismember('Capacitance', sensorData.Properties.VariableNames)
        capCol = 'Capacitance';
    end
    
    if ~isempty(capCol)
        plot(hAxes, t_data, sensorData.(capCol), '--r', 'LineWidth', 1, 'DisplayName', 'Capacitance/Stretch');
    end
    
    xlabel(hAxes, 'Time (s)');
    ylabel(hAxes, 'Sensor Values');
    ylim([-10 20])
    grid(hAxes, 'on');
    legend(hAxes, 'Location', 'northeast');
    xTicks = ceil(min(t_data)):1:floor(max(t_data));
    set(hAxes, 'XTick', xTicks);
    
    % Annotation Legend/Instructions Text Box
    instructionsText = sprintf([ ...
        'Interactions:\n' ...
        '1. Click & drag on timeline to select time window.\n' ...
        '2. Press "a-z" to label window with letter.\n' ...
        '3. Press "1" for "null".\n' ...
        '4. Press "2" to undo last.\n' ...
        '5. Press "3" to save CSV.\n' ...
        '6. Press "4" to clear all.']);
    
    text(0.02, 0.95, instructionsText, 'Parent', hAxes, ...
         'Units', 'normalized', 'FontSize', 10, ...
         'BackgroundColor', 'white', 'EdgeColor', [0.7 0.7 0.7], ...
         'Margin', 8, 'VerticalAlignment', 'top');

    % Set up mouse interaction on axes
    set(hAxes, 'ButtonDownFcn', @startDraw);

    %% Nested Callback Functions
    
    function startDraw(~, ~)
        isDrawing = true;
        cp = hAxes.CurrentPoint;
        startPos = cp(1, 1:2);
        
        if ~isempty(tempRect) && isvalid(tempRect)
            delete(tempRect);
        end
        
        yLim = get(hAxes, 'YLim');
        tempRect = rectangle('Parent', hAxes, ...
            'Position', [startPos(1), yLim(1), 0.001, diff(yLim)], ...
            'FaceColor', [0 0.447 0.741], 'FaceAlpha', 0.2, ...
            'EdgeColor', [0 0.447 0.741], 'LineWidth', 1.5, ...
            'LineStyle', '--');
        
        set(fig, 'WindowButtonMotionFcn', @updateDrawRect);
    end

    function updateDrawRect(~, ~)
        if ~isDrawing, return; end
        
        cp = hAxes.CurrentPoint;
        currentPos = cp(1, 1:2);
        
        xmin = min(startPos(1), currentPos(1));
        xmax = max(startPos(1), currentPos(1));
        width = max(xmax - xmin, 1e-3);
        
        yLim = get(hAxes, 'YLim');
        if isvalid(tempRect)
            set(tempRect, 'Position', [xmin, yLim(1), width, diff(yLim)]);
        end
    end

    function finishDraw(~, ~)
        if ~isDrawing, return; end
        isDrawing = false;
        set(fig, 'WindowButtonMotionFcn', '');
        
        if isempty(tempRect) || ~isvalid(tempRect), return; end
        
        rPos = get(tempRect, 'Position');
        delete(tempRect);
        tempRect = [];
        
        x_start = rPos(1);
        x_stop = rPos(1) + rPos(3);
        
        if abs(x_stop - x_start) < 1e-3
            lastRect = [];
            return;
        end
        
        lastRect = [x_start, x_stop];
        refreshPlot();
    end

    function keyPressCallback(~, evt)
        charKey = evt.Key;
        
        if ~isempty(lastRect)
            switch lower(charKey)
                case {'a','b','c','d','e','f','g','h','i','j',...
                      'k','l','m','n','o','p','q','r','s','t',...
                      'u','v','w','x','y','z'}
                    applyAnnotation(charKey);
                case '1'
                    applyAnnotation("null");
                case '2'
                    undoLastAnnotation();
                case '3'
                    saveCSV();
                case '4'
                    clearAnnotations();
            end
        else
            switch charKey
                case '3'
                    saveCSV();
                case '4'
                    clearAnnotations();
            end
        end
        refreshPlot();
    end

    function applyAnnotation(label)
        if isempty(lastRect), return; end
        t_start = lastRect(1);
        t_stop = lastRect(2);
        
        idx = find((t_data >= t_start) & (t_data <= t_stop));
        if isempty(idx)
            warning('No data points found in selected time range.');
            lastRect = [];
            return;
        end
        
        newAnno = struct('start', t_start, 'stop', t_stop, 'label', string(label));
        annotations(end+1) = newAnno;
        finalLabels(idx) = string(label);
        lastRect = [];
    end

    function undoLastAnnotation()
        if isempty(annotations)
            disp('No annotations to undo.');
            return;
        end
        
        removed = annotations(end);
        annotations(end) = [];
        
        idx = find((t_data >= removed.start) & (t_data <= removed.stop));
        finalLabels(idx) = "null";
    end

    function clearAnnotations()
        annotations = struct('start', {}, 'stop', {}, 'label', {});
        finalLabels = repmat("null", numPoints, 1);
        lastRect = [];
        disp('All annotations cleared.');
    end

    function saveCSV()
        outputData = sensorData;
        outputData.letter_classification = finalLabels;
        
        [~, name, ~] = fileparts(targetFile);
        saveName = sprintf('%s_annotated.csv', name);
        
        try
            writetable(outputData, saveName);
            fprintf('Successfully saved annotated data to: %s\n', saveName);
        catch ME
            error('Failed to save file: %s', ME.message);
        end
    end

    function refreshPlot()
        cla(hAxes);
        hold(hAxes, 'on');
        
        if hasAccelX, plot(hAxes, t_data, sensorData.Accel_X, 'LineWidth', 1.2, 'DisplayName', 'Accel X'); end
        if hasAccelY, plot(hAxes, t_data, sensorData.Accel_Y, 'LineWidth', 1.2, 'DisplayName', 'Accel Y'); end
        if hasAccelZ, plot(hAxes, t_data, sensorData.Accel_Z, 'LineWidth', 1.2, 'DisplayName', 'Accel Z'); end
        if ~isempty(capCol), plot(hAxes, t_data, sensorData.(capCol), '--r', 'LineWidth', 1, 'DisplayName', 'Capacitance/Stretch'); end
        
        grid(hAxes, 'on');
        
        % Plot existing annotations with distinct colors
        colors = lines(max(1, length(annotations)));
        yLim = get(hAxes, 'YLim');
        
        for i = 1:length(annotations)
            anno = annotations(i);
            t_start = anno.start;
            t_stop = anno.stop;
            
            patch(hAxes, [t_start, t_stop, t_stop, t_start], ...
                         [yLim(1), yLim(1), yLim(2), yLim(2)], ...
                         colors(mod(i-1, size(colors,1))+1, :), ...
                         'FaceAlpha', 0.25, 'EdgeColor', 'none');
                     
            midTime = (t_start + t_stop) / 2;
            text(hAxes, midTime, yLim(2) - 0.05*diff(yLim), char(anno.label), ...
                 'HorizontalAlignment', 'center', ...
                 'VerticalAlignment', 'top', ...
                 'FontSize', 11, 'FontWeight', 'bold', ...
                 'Color', 'k', 'BackgroundColor', 'white', ...
                 'EdgeColor', colors(mod(i-1, size(colors,1))+1, :), ...
                 'Margin', 3);
        end
        
        % Highlight active selection waiting for a key press
        if ~isempty(lastRect)
            patch(hAxes, [lastRect(1), lastRect(2), lastRect(2), lastRect(1)], ...
                         [yLim(1), yLim(1), yLim(2), yLim(2)], ...
                         [0.9 0.5 0], 'FaceAlpha', 0.3, 'EdgeColor', [0.9 0.5 0], 'LineWidth', 1.5);
        end
        
        xlabel(hAxes, 'Time (s)');
        ylabel(hAxes, 'Sensor Values');
        legend(hAxes, 'Location', 'northeast');
    end

end