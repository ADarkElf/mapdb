if Script.exists?('bescort'); start_script('bescort', ['dirigible', 'shard']); wait_while{running?('bescort')}; else; end;
