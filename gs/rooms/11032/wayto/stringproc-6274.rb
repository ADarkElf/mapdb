container_action_timeout = 3
open_success_regex = /^You open|^Oh no|(?:is )?already open|^There doesn't seem to be any way to do that|^What were you referring to|^I could not find what you were referring to/
look_in_success_regex = /^In the|^Peering|^You (?:look|absentmindedly)|^There is nothing|^That is closed|^What were you referring to|^I could not find what you were referring to|is stuffed with a variety of/
drag_success_regex = /^You (?:carefully )?(?:remove|grab|reach|slip|tuck)|^Get what/

run_go2_and_wait = proc { |waypoint|
  go2_count = Script.running.find_all { |s| s.name == 'go2' }.length
  force_start_script('go2', [waypoint.to_s])
  wait_while { Script.running.find_all { |s| s.name == 'go2' }.length > go2_count }
}

script = Script.self
river_rest_citizen = (Char.citizenship == "River's Rest")

crystal_amulet = nil
sunwashed_driftwood = nil
containers_opened_by_script = []

if UserVars.lootsack.nil? or UserVars.lootsack.empty?
  loot_container = GameObj.inv.find { |obj| obj.noun =~ /cloak|longcoat|backpack|pack/ }
else
  loot_container = GameObj.inv.find { |obj| obj.name =~ /#{Regexp.escape(UserVars.lootsack.strip)}/i } || GameObj.inv.find { |obj| obj.name =~ /#{Regexp.escape(UserVars.lootsack).sub(' ', ' .*')}/i }
end

worn_containers_cache = nil

all_worn_containers = proc {
  if worn_containers_cache.nil?
    strip_hook_after_wearing_line = proc { |line|
      if line =~ /^You are wearing/
        DownstreamHook.remove('find_all_container_ids')
        nil
      else
        line
      end
    }
    DownstreamHook.add('find_all_container_ids', strip_hook_after_wearing_line)
    saved_silent = script.silent
    saved_want_downstream = script.want_downstream
    saved_want_downstream_xml = script.want_downstream_xml
    script.silent = true
    script.want_downstream = false
    script.want_downstream_xml = true
    clear
    put('inventory containers')
    script.silent = saved_silent
    scrape_deadline = Time.now + 30
    worn_container_ids = []
    while (Time.now < scrape_deadline) and (line = get)
      if line =~ /^You are wearing/
        worn_container_ids = line.scan(/<a exist="([^"]+)"/).flatten
        break
      end
    end
    script.want_downstream = saved_want_downstream
    script.want_downstream_xml = saved_want_downstream_xml
    clear
    worn_containers_cache = worn_container_ids.collect { |id| GameObj[id] }
  end
  worn_containers_cache
}

open_and_reveal_contents = proc { |container|
  next if container.contents.is_a?(Array)

  open_result = dothistimeout "open ##{container.id}", container_action_timeout, open_success_regex
  if container.contents.nil? and open_result =~ /^Oh no|already open/
    dothistimeout "look in ##{container.id}", container_action_timeout, look_in_success_regex
  elsif open_result =~ /^You open|^Oh no|already open|^You glance/
    containers_opened_by_script.push(container)
  end
}

empty_hands

if loot_container
  open_and_reveal_contents.call(loot_container)
  sunwashed_driftwood = loot_container.contents.find { |obj| obj.name == 'piece of sun-washed driftwood' } if river_rest_citizen
  crystal_amulet = loot_container.contents.find { |obj| obj.name == 'crystal amulet' }
end

if crystal_amulet.nil? && sunwashed_driftwood.nil?
  all_worn_containers.call.each do |container|
    next if container == loot_container

    open_and_reveal_contents.call(container)

    if river_rest_citizen
      break if (sunwashed_driftwood = container.contents.find { |obj| obj.name == 'piece of sun-washed driftwood' })
    end
    break if (crystal_amulet = container.contents.find { |obj| obj.name == 'crystal amulet' })
  end
end

if river_rest_citizen && sunwashed_driftwood
  dothistimeout "_drag ##{sunwashed_driftwood.id} right", container_action_timeout, drag_success_regex
  containers_opened_by_script.each { |c| fput "close ##{c.id}" }
elsif crystal_amulet
  dothistimeout "_drag ##{crystal_amulet.id} right", container_action_timeout, drag_success_regex
  containers_opened_by_script.each { |c| fput "close ##{c.id}" }
else
  containers_opened_by_script.each { |c| fput "close ##{c.id}" }

  if $go2_get_silvers
    run_go2_and_wait.call('bank --disable-confirm')
    fput 'unhide' if hidden? or invisible?

    if river_rest_citizen
      withdraw_result = dothistimeout "withdraw 600 silvers", container_action_timeout, /hands you|don't seem to have that much/
      unless withdraw_result =~ /hands you/
        echo "Too poor to go to Wehnimer's Landing"
        exit
      end
      run_go2_and_wait.call('general store --disable-confirm')
      fput 'unhide' if hidden? or invisible?
      fput 'order 11'
      buy_result = dothistimeout "buy", container_action_timeout, /hands you a piece of sun-washed driftwood|Looks like you might buckle under this weight/
      unless buy_result =~ /hands you a piece of sun-washed driftwood/
        echo "Too encumbered to go to Wehnimer's Landing"
        exit
      end
      sunwashed_driftwood = GameObj.right_hand if righthand?('driftwood')
    else
      withdraw_result = dothistimeout "withdraw 2000 silvers", container_action_timeout, /hands you|don't seem to have that much/
      unless withdraw_result =~ /hands you/
        echo "Too poor to go to Wehnimer's Landing"
        exit
      end
      run_go2_and_wait.call('alchemist --disable-confirm')
      fput 'unhide' if hidden? or invisible?
      fput 'order 15'
      buy_result = dothistimeout "buy", container_action_timeout, /hands you a crystal amulet|Looks like you might buckle under this weight/
      unless buy_result =~ /hands you a crystal amulet/
        echo "Too encumbered to go to Wehnimer's Landing"
        exit
      end
      crystal_amulet = GameObj.right_hand if righthand?('amulet')
    end

    run_go2_and_wait.call('bank --disable-confirm')
    fput 'unhide' if hidden? or invisible?
    fput 'deposit all'
    run_go2_and_wait.call('11032 --disable-confirm')
  else
    echo 'You have no crystal amulet!  If you want this script to buy you one, issue the command:'
    echo 'go2 --getsilvers=on'
    fill_hands
    exit
  end
end

if river_rest_citizen && sunwashed_driftwood
  fput 'put my driftwood in log'
else
  fput 'put my crystal amulet in log'
end

move 'go log'
fill_hands

