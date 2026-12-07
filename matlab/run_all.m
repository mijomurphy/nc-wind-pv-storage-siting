%% RUN_ALL  Runs the whole project unattended: site selection, then the analysis.
% 1) Fill in my_keys.m   2) Set this folder as MATLAB's Current Folder   3) Type: run_all
% A log of everything printed is saved to run_all_log.txt.
% Design case: 305 m wetland buffer (results/, results_analysis/).
% Comparison: wetlands only, no buffer (results_wetland0/; its analysis in results_wetland0_analysis/).
clearvars; close all;   % fresh workspace, so nothing left over from an earlier session can interfere
diary('run_all_log.txt'); diary on;
t0 = tic;
fprintf('Started %s\n', char(datetime('now')));
site_selection;
fprintf('\nDesign site selection finished after %.1f min\n', toc(t0)/60);
if siteFound
    project_analysis;
else
    fprintf('\nNo viable site with the 305 m wetland buffer; skipping its analysis.\n');
end
fprintf('\nDesign case done after %.1f min (%s)\n', toc(t0)/60, char(datetime('now')));
% comparison: wetlands excluded with no buffer (re-uses all cached downloads)
OVERRIDE = struct('wetland_m', 0, 'outDir', 'results_wetland0'); %#ok<NASGU> % read inside site_selection
site_selection;
clear OVERRIDE
if siteFound && ~exist(fullfile('results', 'final_site.mat'), 'file')
    % the 305 m case had no site, so analyze the no-buffer site instead
    copyfile(fullfile('results_wetland0', 'final_site.mat'), fullfile('results', 'final_site.mat'));
    project_analysis;
    movefile('results_analysis', 'results_wetland0_analysis');
    delete(fullfile('results', 'final_site.mat'));
end
fprintf('\nAll done after %.1f min (%s)\n', toc(t0)/60, char(datetime('now')));
diary off;
