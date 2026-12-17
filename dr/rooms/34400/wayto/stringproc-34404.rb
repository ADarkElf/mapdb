loop{fput 'turn sconce';status = matchfindword 'you ? down','You ? up';pause;break if status == 'pull'};move 'go door'
