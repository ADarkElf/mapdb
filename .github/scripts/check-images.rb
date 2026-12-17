#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks a game's map images against its built map:
#
#   ruby .github/scripts/check-images.rb <images dir> <mapdb-<game>.json> \
#     [--base <images dir on the base branch>] [--other <another game's images dir>]...
#
# Clients fetch an image only when they have no file of that name, and Lich
# keeps both games' images in one directory (MAP_DIR). So a name must always
# mean the same picture: --base and --other check that.
#
# Errors (exit 1):
#   - anything in the directory that isn't a plain file with a .png, .gif,
#     .jpg or .jpeg name, or whose bytes aren't a PNG, GIF or JPEG
#   - a file over MAX_BYTES
#   - two names that differ only by case (one would overwrite the other on
#     Windows and macOS)
#   - with --base, a name the base branch has with different bytes: players who
#     have the old picture would never get the new one
#   - with --other, a name the other game also has: a player of both games would
#     keep whichever came first
#   (both ignore case, for the same reason as above)
#   - a room whose "image" has no file here: Lich would show no map for it
# Warnings:
#   - an image no room refers to
#   - bytes of one format under another format's extension (the maps from the
#     old server have a few; a room names the file, so it can't just be renamed)
# Standard library only; reads the files, never runs or decodes them.
require "json"
require "optparse"

MAX_BYTES = 5 * 1024 * 1024
MAGIC = { "png" => "\x89PNG\r\n\x1A\n".b, "gif" => "GIF8".b, "jpeg" => "\xFF\xD8\xFF".b }.freeze
EXT   = { ".png" => "png", ".gif" => "gif", ".jpg" => "jpeg", ".jpeg" => "jpeg" }.freeze

base = nil
others = []
parser = OptionParser.new("usage: check-images.rb <images dir> <mapdb json> [--base DIR] [--other DIR]...")
parser.on("--base DIR") { |d| base = d }
parser.on("--other DIR") { |d| others << d }
dir, map, *extra = parser.parse(ARGV)
abort parser.banner unless dir && map && extra.empty?
# A mistyped directory must not turn a check off.
[dir, base, *others].compact.each { |d| abort "#{d} is missing" unless File.directory?(d) }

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

if base
  old = Dir.children(base).group_by(&:downcase)
  names.each do |name|
    path = File.join(dir, name)
    next unless File.file?(path) && !File.symlink?(path)
    changed = old.fetch(name.downcase, []).any? { |was| File.binread(File.join(base, was)) != File.binread(path) }
    errors << "#{path}: replaces a picture players may already have; give the new picture a new name" if changed
  end
end
others.each do |other|
  taken = Dir.children(other).to_h { |name| [name.downcase, name] }
  names.each do |name|
    twin = taken[name.downcase]
    errors << "#{dir}/#{name}: #{other}/#{twin} has the same name; Lich keeps both games' images in one directory" if twin
  end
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
