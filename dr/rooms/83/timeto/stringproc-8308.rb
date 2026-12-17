unless (Account.subscription == 'PREMIUM' || UserVars.premium || ['DRF', 'DRX'].include?(XMLData.game)) then nil else 10 end
