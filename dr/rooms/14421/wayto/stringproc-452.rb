move 'go dock'
if Room.current.id == 14421
echo 'Waiting for docks... '
fput 'hide'
end
waitfor 'The barge pulls into dock and its crew quickly ties the barge off.'
move 'go dock'
