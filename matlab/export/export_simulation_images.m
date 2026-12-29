% Image export from the original run_single_simulation.m.
% This script consumes the solved model and metadata in its caller workspace.
    disp('--- 步骤 4: 自动导出图像 (V21 最终版) ---');

    % --- 【【【【 V21 修正：在这里定义临时文件夹路径 】】】】 ---
    % Use the same isolated geometry directory as main_D21origin.m.

    WORK_DIR = pwd;
    MAIN_D21ORIGIN_TEMP_FIG_FOLDER = fullfile(WORK_DIR, 'temp_figs');
    % --- V21 修正结束 ---

% ---------------------------------------------------------------------------------------
% ---------------------------------------------------------------------------------------
% ---------------------------------------------------------------------------------------

% --- a. 【【 V18 修正：创建动态文件夹 】】】 ---
base_output_folder = fullfile(workflow_output_root, 'export_images');

random_id = randi(99999); % 生成一个 1 到 99999 之间的随机整数

run_folder_name = sprintf('N=%d_%s_mu=%.2f_sigma=%.2f_R0=%.3f_C=%g_ID=%05d', N_val, dist_name_simple, mu, sigma, R0_val, C_RATE_TO_RUN, random_id);

% A repeated seed generates the same identifier. Keep existing runs intact.
while isfolder(fullfile(base_output_folder, run_folder_name))
    random_id = randi(99999);
    run_folder_name = sprintf('N=%d_%s_mu=%.2f_sigma=%.2f_R0=%.3f_C=%g_ID=%05d', N_val, dist_name_simple, mu, sigma, R0_val, C_RATE_TO_RUN, random_id);
end

% --- 【【 V19 新增：泰森多边形图的子文件夹 】】】 ---
% --- 【【 已按 1, 2, 3 顺序重命名 】】】 ---
folder_voronoi_figs = fullfile(base_output_folder, run_folder_name, '3_Voronoi_Geometry');
folder_c = fullfile(base_output_folder, run_folder_name, '1_Concentration');
folder_stress = fullfile(base_output_folder, run_folder_name, '2_Stress');
folder_c_rate = fullfile(base_output_folder, run_folder_name, 'C-rate');

if ~isfolder(folder_voronoi_figs)
    mkdir(folder_voronoi_figs);
end
if ~isfolder(folder_c)
    mkdir(folder_c);
end
if ~isfolder(folder_stress)
    mkdir(folder_stress);
end
if ~isfolder(folder_c_rate)
    mkdir(folder_c_rate);
end
fprintf('... 图像将分类保存到: %s\n', fullfile(base_output_folder, run_folder_name));

try
    disp('... C-rate 纯色图 ...');

    % 1. 获取 C-rate 值
    c_rate_val = C_RATE_TO_RUN; %
    %    根据 C-rate 选择一个 RGB 颜色 (0-1范围)

% -----------------------------------------------------------
    % 2. 【【【【 连续颜色映射 (V22 升级版) 】】】】
    %    使用插值法，覆盖所有 C-rate，让 3C, 4C 等都有不同颜色
    % -----------------------------------------------------------

    % A. 定义关键锚点 (C-rate 数值)
    % 我们定义一条从低倍率到高倍率的路线
    c_anchors = [0.5,  1.0,  2.0,  3.0,  4.0,  5.0];

    % B. 定义对应的颜色锚点 (RGB)
    % 每一行对应上面的一个 C-rate
    rgb_anchors = [
        0.0, 0.0, 0.5;  % 0.5C: 深海军蓝 (Dark Navy)
        0.0, 0.0, 1.0;  % 1.0C: 纯蓝 (Blue)
        0.0, 1.0, 1.0;  % 2.0C: 青色 (Cyan)
        0.0, 1.0, 0.0;  % 3.0C: 纯绿 (Green) -> 【解决了3C的问题】
        1.0, 0.6, 0.0;  % 4.0C: 橙色 (Orange) -> 【解决了4C的问题】
        0.6, 0.0, 0.0   % 5.0C: 深红 (Dark Red)
    ];

    % C. 计算当前 C-rate 的颜色
    if c_rate_val <= min(c_anchors)
        % 如果小于等于 0.5，使用深蓝
        rgb_color = rgb_anchors(1, :);
    elseif c_rate_val >= max(c_anchors)
        % 如果大于等于 5，使用深红
        rgb_color = rgb_anchors(end, :);
    else
        % 【关键】如果在中间 (比如 3.5)，使用线性插值自动混合颜色
        rgb_color = interp1(c_anchors, rgb_anchors, c_rate_val, 'linear');
    end

% 确保颜色值在 0-1 之间 (防止插值溢出)
    rgb_color = max(0, min(1, rgb_color));
    fprintf('...... C-rate = %g, 计算出的 RGB = [%.2f %.2f %.2f]\n', c_rate_val, rgb_color);

% 3. 创建 512x512 图像
    image_size = [512, 512];
    R_channel = ones(image_size) * rgb_color(1);
    G_channel = ones(image_size) * rgb_color(2);
    B_channel = ones(image_size) * rgb_color(3);
    solid_color_image = cat(3, R_channel, G_channel, B_channel);

% 4. 保存图像 (文件名格式如 0.5C.png, 5C.png)
    filename_c_rate = fullfile(folder_c_rate, sprintf('%gC.png', c_rate_val));
    imwrite(solid_color_image, filename_c_rate);

    fprintf('...... 已保存: %s\n', filename_c_rate);

fprintf('-----------------------------------------------------------\n');

catch c_rate_err
    fprintf(2, 'Required C-rate image could not be exported to: %s\n', folder_c_rate);
    rethrow(c_rate_err);
end
% --- 【【【【 新增模块 V3 结束 】】】】 ---

fprintf('------------------------------------------------\n');
orientation_name = '05_Voronoi_Theta_Colored.png';
orientation_source = fullfile(MAIN_D21ORIGIN_TEMP_FIG_FOLDER, orientation_name);
orientation_rgb = imread(orientation_source);
voronoi_temp_files = dir(fullfile(MAIN_D21ORIGIN_TEMP_FIG_FOLDER, '*.png'));
for file_idx = 1:numel(voronoi_temp_files)
    file_name = voronoi_temp_files(file_idx).name;
    if ~strcmp(file_name, orientation_name)
        movefile(fullfile(MAIN_D21ORIGIN_TEMP_FIG_FOLDER, file_name), ...
            fullfile(folder_voronoi_figs, file_name));
    end
end

% ---------------------------------------------------------------------------------------
% ---------------------------------------------------------------------------------------
% --- b. 定义绘图组 (Plot Groups) ---

% 绘图组 1: 浓度 (c)
    pg_c = model.result.create('pg_c', 'PlotGroup2D');
    pg_c.label('浓度 (c)');
    surf_c = pg_c.feature.create('surf_c', 'Surface');
    surf_c.set('expr', 'c');
    surf_c.set('colortable', 'Rainbow'); % 彩色图

%surf_c.set('colortable', 'GrayScale');% 灰度图

% --- 【【【【 V13 修正 (来自 COMSOL_Log_V12.m) 】】】】 ---
    surf_c.set('rangecoloractive', true); % <-- 你找到的! (☑ 手动控制)
    surf_c.set('rangecolormax', '4.5E4');  % <-- 你找到的! (最大值)
    surf_c.set('rangecolormin', '0');
    % --- 修正结束 ---

% 绘图组 2: von Mises 应力 (solid.mises)
    pg_stress = model.result.create('pg_stress', 'PlotGroup2D');
    pg_stress.label('von Mises 应力');
    surf_stress = pg_stress.feature.create('surf_stress', 'Surface');
    surf_stress.set('expr', 'solid.mises');

surf_stress.set('colortable', 'Prism'); % 彩色图

%surf_stress.set('colortable', 'GrayScale'); % 灰度图

% --- 【【【【 V13 修正 (来自 COMSOL_Log_V12.m) 】】】】 ---
    surf_stress.set('rangecoloractive', true); % <-- 你找到的! (☑ 手动控制)
    surf_stress.set('rangecolormax', '5E8');    % <-- 你找到的! (最大值)
    surf_stress.set('rangecolormin', '0');
    % --- 修正结束 ---

% ---------------------------------------------------------------------------------------
% ---------------------------------------------------------------------------------------
    % --- c. 定义图像导出器 ---
    img_export = model.result.export.create('img1', 'Image');

img_export.set('size', 'manualweb'); % <-- 1. (设置预设为 "手动")
    img_export.set('lockratio', 'off');    % <-- 2. (解锁宽高比)
    img_export.set('width', 512);          % <-- 3. (设置宽度, 数字)
    img_export.set('height', 512);         % <-- 4. (设置高度, 数字)

% 【【【【 新增：设置分辨率为 96 DPI 】】】】
    img_export.set('resolution', 120);
    % 【【【【 新增结束 】】】】

    img_export.set('unit', 'px'); % (这一行现在是多余的, 但保留也无妨)

% --- d. 循环遍历所有时间步并导出 ---
            fprintf('------------------------------------------------\n');
                    fprintf('------------------------------------------------\n');
    disp('... 开始循环导出时间帧 ...');
    % Use the time vector configured alongside the COMSOL study list.
    tlist_values = workflow_time_values;
    fprintf('... 将使用预定义的时间列表: %s (共 %d 帧)\n', TLIST_TO_RUN, length(tlist_values));
    % --- 修正结束 ---

    for i = 1:length(tlist_values)
        current_time = tlist_values(i);
        sol_index = i; % COMSOL 索引从 1 开始

        % --- 导出浓度 ---
        pg_c.set('solnum', sol_index);
        img_export.set('plotgroup', 'pg_c');
        % --- 【【 V18 修正：使用新路径 】】 ---
        filename_c = fullfile(folder_c, sprintf('concentration_t%05.0f.png', current_time));
        img_export.set('filename', filename_c);
        img_export.run();
        if i == 1
            registered = match_particle_extent(orientation_rgb, imread(filename_c));
            imwrite(registered, fullfile(folder_voronoi_figs, orientation_name));
        end

        % --- 导出应力 ---
        pg_stress.set('solnum', sol_index);
        img_export.set('plotgroup', 'pg_stress');
        filename_stress = fullfile(folder_stress, sprintf('stress_mises_t%05.0f.png', current_time));
        img_export.set('filename', filename_stress);
        img_export.run();

        fprintf('... 已导出: t = %.0f s (浓度 & 应力)\n', current_time);
    end

    % A successful export must be immediately usable by the Python loader.
    validate_simulation_exports(fullfile(base_output_folder, run_folder_name), ...
        workflow_time_values, C_RATE_TO_RUN);
    disp('--- 步骤 4 自动化导出完成! ---');
    fprintf('-----------------------------------------------------------\n');

% --- 步骤 5: (可选) 正在保存包含【完整解】的 .mph 模型文件 ---
    disp('--- 步骤 5: 正在保存包含【完整解】的 .mph 模型文件 ---');

    % 使用你在步骤 4a (第 184 行) 中创建的文件夹名称和路径
    mph_filename = fullfile(base_output_folder, run_folder_name, [run_folder_name '.mph']);

    mphsave(model, mph_filename);

    %fprintf('... .mph 模型 (包含解) 已保存到: %s\n', mph_filename);
    fprintf('-----------------------------------------------------------\n');
    fprintf('-----------------------------------------------------------\n');
    fprintf('-----------------------------------------------------------\n');

fprintf('... 本次运行的 ID 为: %05d\n', random_id); % <-- 【【【【 新增的日志行 】】】】

fprintf('-----------------------------------------------------------\n');
       fprintf('-----------------------------------------------------------\n');
        fprintf('-----------------------------------------------------------\n');

% --- 【【【【 新增：打印 mu 和 sigma 】】】】 ---
fprintf('... 本次运行均值 (mu) 为: %g\n', mu);
fprintf('... 本次运行标准差 (sigma) 为: %g\n', sigma);
% --- 【【【【 修改结束 】】】】 ---

fprintf('-----------------------------------------------------------\n');

function output = match_particle_extent(source, reference)
    [sy, sx] = find(any(source < 242, 3));
    [ry, rx] = find(any(reference < 242, 3));
    assert(~isempty(sx) && ~isempty(rx), 'BatteryWorkflow:EmptyParticle', ...
        'Cannot determine the particle extent.');
    ys = min(ry):max(ry);
    xs = min(rx):max(rx);
    crop = source(min(sy):max(sy), min(sx):max(sx), :);
    output = repmat(uint8(255), size(reference));
    output(ys, xs, :) = imresize(crop, [numel(ys), numel(xs)], 'nearest');
    mask = imfill(any(reference < 242, 3), 'holes');
    fitted = imfill(any(output < 242, 3), 'holes');
    assert(nnz(mask & fitted) >= 0.98 * nnz(mask | fitted), ...
        'BatteryWorkflow:ExtentMismatch', 'Orientation and field footprints do not match.');
end
