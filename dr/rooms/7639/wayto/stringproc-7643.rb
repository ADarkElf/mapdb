fput 'search rocky ledge'; move 'climb shrub';fput 'peer path'
dir = matchfindword "Peering closely at a faint path, you realize you would need to head ?"
move 'down'
sleep 2 if running?('agoto')
move dir
