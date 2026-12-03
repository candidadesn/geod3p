function d3d_test3d(scenDir)
%D3D_TEST3D  Checks the sediment / T-S / 3D products on the west_3d scenario runs.
%   d3d_test3d('D:\tjakarta\tjakarta\scenario_test')  -> writes test3d_log.txt there
here = fileparts(fileparts(mfilename('fullpath'))); addpath(here);
lg = fopen(fullfile(scenDir,'test3d_log.txt'),'w'); c = onCleanup(@() fclose(lg));
nOk = 0; nBad = 0;
    function ok(name,cond,info)
        if nargin < 3, info = ''; end
        if cond, nOk = nOk + 1; s = 'PASS'; else, nBad = nBad + 1; s = 'FAIL'; end
        fprintf(lg,'%s  %s  %s\n',s,name,info); fprintf('%s  %s  %s\n',s,name,info);
    end
    function tryit(name,f)
        try, f(); catch ME, ok(name,false,ME.message); end
    end

for run = {'ts','sed'}
    r = run{1};
    M = d3d.Model(fullfile(scenDir,['trim-west_3d_' r '.dat']));
    H = d3d.Model(fullfile(scenDir,['trih-west_3d_' r '.dat']));
    t = numel(M.time);
    ok([r ' kmax'],M.kmax == 5,sprintf('kmax=%d nt=%d con=%s',M.kmax,t,strjoin(M.namcon,'|')));
    ids = M.products();
    tryit([r ' salinity map'],@() chk(M.field('con:1',t,1,1),[r ' salinity surface'],[0 40]));
    tryit([r ' temperature map'],@() chk(M.field('con:2',t,2,1),[r ' temperature bottom'],[20 40]));
    tryit([r ' strat'],@() chk(M.field('strat:1',t,1,1),[r ' salinity strat'],[-20 20]));
    tryit([r ' field3'],@() chk(M.field3('speed',t),[r ' 3D speed'],[0 5]));
    tryit([r ' zc'],@() zchk(M,t,r));
    tryit([r ' his con'],@() chk(H.hisField('con:1',numel(H.time),3,1),[r ' his salinity davg'],[25 40]));
    tryit([r ' pointSeries con'],@() psChk(M,r));
    if strcmp(r,'sed')
        ok('sed products',all(ismember({'ssc','bedchg','bedlvl','sedtr'},ids)),strjoin(ids,','));
        tryit('ssc',@() chk(M.field('ssc',t,3,1),'sed SSC davg',[-1e-3 50]));
        tryit('bedchg',@() chk(M.field('bedchg',t,1,1),'sed bed change',[-20 20]));
        tryit('bedlvl',@() chk(M.field('bedlvl',t,1,1),'sed bed level',[-50 500]));
        tryit('sedtr',@() chk(M.field('sedtr',t,1,1),'sed transport',[0 1]));
        tryit('his bedchg',@() chk(H.hisField('bedchg',numel(H.time),1,1),'his bed change',[-20 20]));
        tryit('field3 ssc',@() chk(M.field3('ssc',t),'3D SSC',[-1e-3 50]));
    end
end
tryit('GUI 3D tab',@() guiChk(scenDir));
fprintf(lg,'\n%d passed, %d failed\n',nOk,nBad); fprintf('\n%d passed, %d failed\n',nOk,nBad);

    function chk(F,name,rng)
        v = F(isfinite(F));
        ok(name,~isempty(v) && min(v) >= rng(1) && max(v) <= rng(2), ...
            sprintf('n=%d min=%.4g mean=%.4g max=%.4g',numel(v),min(v),mean(v),max(v)));
    end
    function zchk(M,t,r)
        [Zc,Zi] = M.zc(t); d = diff(Zi,1,3);
        ok([r ' sigma z'],all(d(isfinite(d)) <= 1e-6) && size(Zc,3) == M.kmax, ...
            sprintf('top mean %.3f, bottom mean %.3f',mean(Zi(:,:,1),'all','omitnan'),mean(Zi(:,:,end),'all','omitnan')));
    end
    function psChk(M,r)
        [n,m] = find(M.act,1);
        S = M.pointSeries(n,m,{'con:1','strat:2'},1:10:numel(M.time),3,1);
        ok([r ' pointSeries'],all(isfinite(S.con_1(:))),sprintf('salinity %.3f..%.3f',min(S.con_1),max(S.con_1)));
    end
    function guiChk(scenDir)
        app = D3DApp();
        app.loadFiles({fullfile(scenDir,'trim-west_3d_sed.dat')});
        ok('GUI loaded',~isempty(app.Map));
        app.selectTab('Vertical / 3D');
        drawnow; pause(1);
        tb = findall(app.Fig,'Type','uitab','Title','Vertical / 3D');
        bt = findall(tb,'Type','uibutton','Text','Plot');
        ax = findall(tb,'Type','axes');
        dv = findall(tb,'Type','uidropdown');
        ok('GUI 3D variables',any(cellfun(@(x) any(strcmp(x,'ssc')),{dv.ItemsData})),sprintf('%d dropdowns',numel(dv)));
        ok('GUI 3D tab built',~isempty(bt) && ~isempty(ax));
        app.Fig.Visible = 'on'; app.selectTab('Vertical / 3D'); % left open for a visual check
    end
end
