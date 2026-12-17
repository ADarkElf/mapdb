if Script.exists?('bescort'); start_script('bescort', ['dirigible', 'aesry']); wait_while{running?('bescort')}; else; end;
