fput 'peer church'
dir = matchfindword "You recall that the path you traced to the church lies to the ?","you manage to spy a suitable path to the ?"
sleep 2
move 'climb trunk'
sleep 2 if running?('agoto')
move dir
