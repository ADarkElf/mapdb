attempts = 0;moved = false;loop do;waitrt?;moved = move('go path');break if moved;fput 'search';attempts += 1;break if attempts >= 5;end;moved
