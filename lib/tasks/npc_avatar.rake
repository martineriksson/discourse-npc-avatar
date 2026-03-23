# frozen_string_literal: true

desc "Assign NPC Wojak avatar to all users without a custom avatar"
task "npc_avatar:backfill" => :environment do
  upload = NpcAvatar::Assigner.npc_upload
  if upload.nil?
    puts "ERROR: Could not create or find NPC upload"
    exit 1
  end

  puts "NPC upload ID: #{upload.id}"

  count = 0
  User
    .real
    .where(uploaded_avatar_id: nil)
    .where("id > 0")
    .find_each do |user|
      NpcAvatar::Assigner.assign!(user)
      count += 1
      print "." if count % 10 == 0
    end

  puts
  puts "Assigned NPC avatar to #{count} users"
end
