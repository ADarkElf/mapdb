loop { wait_until { Spell[704].affordable? }; result = cast(704, 'oil painting'); break unless result =~ /Spell Hindrance/ } 
