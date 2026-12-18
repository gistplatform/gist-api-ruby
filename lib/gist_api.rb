# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

require_relative "gist_api/version"
require_relative "gist_api/errors"
require_relative "gist_api/transport"
require_relative "gist_api/list"
require_relative "gist_api/resources/base"
require_relative "gist_api/resources/campaigns"
require_relative "gist_api/resources/contacts"
require_relative "gist_api/resources/conversations"
require_relative "gist_api/resources/events"
require_relative "gist_api/resources/forms"
require_relative "gist_api/resources/segments"
require_relative "gist_api/resources/subscription_types"
require_relative "gist_api/resources/tags"
require_relative "gist_api/resources/teams"
require_relative "gist_api/resources/teammates"
require_relative "gist_api/client"

module GistAPI
end
