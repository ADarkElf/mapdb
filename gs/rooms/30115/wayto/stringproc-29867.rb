fput('west')
while Room.current.id == 30115
  fput('north')
  waitrt?
end
if Room.current.id != 29867
  $go2_restart = true
end

