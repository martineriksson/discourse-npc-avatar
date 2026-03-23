# frozen_string_literal: true

require "rails_helper"

RSpec.describe NpcAvatar::Assigner do
  fab!(:user)

  before { described_class.plugin_directory = File.expand_path("../../..", __dir__) }

  after { PluginStore.remove(NpcAvatar::PLUGIN_NAME, described_class::PLUGIN_STORE_KEY) }

  describe ".needs_npc?" do
    it "returns true for a user without an avatar" do
      user.update_column(:uploaded_avatar_id, nil)
      expect(described_class.needs_npc?(user.reload)).to eq(true)
    end

    it "returns false for a user with an avatar" do
      upload = Fabricate(:upload, user: user)
      user.update_column(:uploaded_avatar_id, upload.id)
      expect(described_class.needs_npc?(user.reload)).to eq(false)
    end

    it "returns false for system user (id = -1)" do
      expect(described_class.needs_npc?(Discourse.system_user)).to eq(false)
    end
  end

  describe ".npc_upload" do
    it "creates an upload from the bundled image" do
      upload = described_class.npc_upload
      expect(upload).to be_persisted
      expect(upload.original_filename).to eq("npc-wojak.png")
    end

    it "caches the upload ID in PluginStore" do
      upload = described_class.npc_upload
      cached_id = PluginStore.get(NpcAvatar::PLUGIN_NAME, described_class::PLUGIN_STORE_KEY)
      expect(cached_id).to eq(upload.id)
    end

    it "returns cached upload on subsequent calls" do
      first = described_class.npc_upload
      second = described_class.npc_upload
      expect(second.id).to eq(first.id)
    end

    it "re-creates the upload if the cached one was deleted" do
      first = described_class.npc_upload
      first_id = first.id
      first.destroy!

      second = described_class.npc_upload
      expect(second).to be_persisted
      expect(second.id).not_to eq(first_id)
    end
  end

  describe ".assign!" do
    it "sets the NPC avatar on the user" do
      user.update_column(:uploaded_avatar_id, nil)
      described_class.assign!(user)

      user.reload
      npc = described_class.npc_upload
      expect(user.uploaded_avatar_id).to eq(npc.id)
      expect(user.user_avatar.custom_upload_id).to eq(npc.id)
    end
  end

  describe "event hooks" do
    it "assigns NPC when user_updated fires for avatar-less user" do
      user.update_column(:uploaded_avatar_id, nil)
      user.reload
      DiscourseEvent.trigger(:user_updated, user)

      user.reload
      expect(user.uploaded_avatar_id).to eq(described_class.npc_upload.id)
    end

    it "does not reassign when user already has an avatar" do
      upload = Fabricate(:upload, user: user)
      user.update!(uploaded_avatar_id: upload.id)
      user.user_avatar.update!(custom_upload_id: upload.id)

      DiscourseEvent.trigger(:user_updated, user)

      user.reload
      expect(user.uploaded_avatar_id).to eq(upload.id)
    end
  end
end
