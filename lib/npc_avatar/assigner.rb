# frozen_string_literal: true

module NpcAvatar
  class Assigner
    PLUGIN_STORE_KEY = "npc_upload_id"

    class << self
      attr_accessor :plugin_directory

      def needs_npc?(user)
        user.uploaded_avatar_id.nil? && user.id > 0 && user.human?
      end

      def assign!(user)
        upload = npc_upload
        return if upload.nil?

        user.user_avatar.update!(custom_upload_id: upload.id)
        user.update!(uploaded_avatar_id: upload.id)
      end

      def npc_upload
        cached_id = PluginStore.get(NpcAvatar::PLUGIN_NAME, PLUGIN_STORE_KEY)

        if cached_id.present?
          upload = Upload.find_by(id: cached_id)
          return upload if upload
        end

        upload = create_npc_upload
        PluginStore.set(NpcAvatar::PLUGIN_NAME, PLUGIN_STORE_KEY, upload.id) if upload&.persisted?
        upload
      end

      private

      def create_npc_upload
        image_path = File.join(plugin_directory, "assets", "images", "npc-wojak.png")
        unless File.exist?(image_path)
          Rails.logger.warn("discourse-npc-avatar: NPC image not found at #{image_path}")
          return nil
        end

        tempfile = File.open(image_path)
        upload =
          UploadCreator.new(tempfile, "npc-wojak.png", skip_validations: true).create_for(
            Discourse.system_user.id,
          )

        if upload.errors.any?
          Rails.logger.warn(
            "discourse-npc-avatar: Failed to create NPC upload: #{upload.errors.full_messages.join(", ")}",
          )
          return nil
        end

        upload
      ensure
        tempfile&.close
      end
    end
  end
end
