#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks a game's map images against its built map:
#
#   ruby .github/scripts/check-images.rb <images dir> <mapdb-<game>.json>
#
# Errors (exit 1):
#   - anything in the directory that isn't a plain file with a .png, .gif,
#     .jpg or .jpeg name, or whose bytes aren't a PNG, GIF or JPEG
#   - a file over MAX_BYTES
#   - two names that differ only by case (one would overwrite the other on
#     Windows and macOS)
#   - a room whose "image" has no file here: Lich would show no map for it
# Warnings:
#   - an image no room refers to
#   - bytes of one format under another format's extension (the maps from the
#     old server have a few; a room names the file, so it can't just be renamed)
# Standard library only; reads the files, never runs or decodes them.
require "json"

MAX_BYTES = 5 * 1024 * 1024
MAGIC = { "png" => "\x89PNG\r\n\x1A\n".b, "gif" => "GIF8".b, "jpeg" => "\xFF\xD8\xFF".b }.freeze
EXT   = { ".png" => "png", ".gif" => "gif", ".jpg" => "jpeg", ".jpeg" => "jpeg" }.freeze

dir, map = ARGV
abort "usage: check-images.rb <images dir> <mapdb json>" unless dir && map
abort "#{dir} is missing" unless File.directory?(dir)

errors = []
warnings = []
names = Dir.children(dir).sort
names.each do |name|
  path = File.join(dir, name)
  unless File.file?(path) && !File.symlink?(path)
    errors << "#{path}: not a plain file"
    next
  end
  ext = EXT[File.extname(name).downcase]
  errors << "#{path}: not a .png, .gif, .jpg or .jpeg name" unless ext
  size = File.size(path)
  errors << "#{path}: #{(size / 1_048_576.0).round(1)} MB is over the #{MAX_BYTES / 1_048_576} MB limit" if size > MAX_BYTES
  head = File.binread(path, 8).to_s
  kind = MAGIC.find { |_, magic| head.start_with?(magic) }&.first
  if kind.nil?
    errors << "#{path}: contents are not a PNG, GIF or JPEG image"
  elsif ext && kind != ext
    warnings << "#{path}: a #{kind.upcase} image under a #{File.extname(name)} name"
  end
end
names.group_by(&:downcase).each_value do |group|
  errors << "#{dir}: names differ only by case: #{group.join(', ')}" if group.size > 1
end

rooms = JSON.parse(File.read(map))
wanted = rooms.filter_map { |room| room["image"] }.tally
(wanted.keys - names).sort.each do |name|
  errors << "#{dir}/#{name}: missing, but #{wanted[name]} room(s) use it as their image"
end
(names - wanted.keys).each { |name| warnings << "#{dir}/#{name}: no room uses this image" }

warnings.each { |w| puts "warning: #{w}" }
errors.each { |e| puts "error: #{e}" }
puts "#{dir}: #{names.size} images, #{wanted.size} referenced by #{wanted.values.sum} rooms; #{errors.size} errors, #{warnings.size} warnings"
exit(errors.empty? ? 0 : 1)
