#!/usr/bin/env ruby
# frozen_string_literal: true

require "stringio"
require_relative "../lib/gist_api"
require_relative "smoke_more"

class Smoke
  include SmokeMore

  class Skip < StandardError; end

  def initialize(client)
    @client = client
    @failures = 0
    @email = "gist-api-smoke+#{Time.now.to_i}@mailinator.com"
    @teammate_id = nil
    @contact_id = nil
    @conversation_id = nil
    @message_id = nil
    @smoke_tag_id = nil
    @conversation_tag_id = nil
    @stamp = Time.now.to_i
    @teammate_email = nil
  end

  def run
    check_teams
    check_resources
    check_contacts
    check_pagination
    check_event
    check_conversations
    check_more
    check_tags
    check_contact_delete
    check_errors
    exit(@failures.zero? ? 0 : 1)
  end

  private

  def check_teams
    teammates = step("teammates.list") { @client.teammates.list.to_a }
    teams = step("teams.list") { @client.teams.list.to_a }
    @teammate_id = find_first("teammates", teammates, @client.teammates)
    @teammate_email = teammates&.first&.fetch("email", nil)
    find_first("teams", teams, @client.teams)
  end

  def check_resources
    list_and_find("segments", @client.segments)
    list_and_find("forms", @client.forms)
    list_and_find("campaigns", @client.campaigns)
    list_and_find("subscription_types", @client.subscription_types)
    # events has no find method
    step("events.list") { @client.events.list(event_type: "all").to_a }
  end

  def check_event
    step("events.track") do
      need!(@contact_id, "contact was not created")
      @client.events.track(event_name: "gist_api smoke", email: @email)
    end
  end

  def check_contacts
    contact = step("contacts.create") { @client.contacts.create(email: @email, name: "Smoke Test") }
    @contact_id = contact && contact["id"]
    step("contacts.find") do
      id = need!(@contact_id, "contact was not created")
      raise "find returned a different id" unless @client.contacts.find(id)["id"] == id
    end
    step("contacts.find_by") do
      id = need!(@contact_id, "contact was not created")
      raise "find_by returned a different id" unless @client.contacts.find_by(email: @email)["id"] == id
    end
    step("contacts.create upsert") do
      id = need!(@contact_id, "contact was not created")
      updated = @client.contacts.create(email: @email, name: "Smoke Test 2")
      raise "upsert returned a different id" unless updated["id"] == id
      raise "upsert did not return the new name" unless updated["name"] == "Smoke Test 2"
    end
  end

  def check_pagination
    page = step("contacts.list") { @client.contacts.list(per_page: 2) }
    return skip("contacts.list next_page", "contacts.list failed") if page.nil?
    return skip("contacts.list next_page", "there is no next page") unless page.next_page?

    step("contacts.list next_page") do
      following = page.next_page
      raise "next_page did not return a GistAPI::List" unless following.is_a?(GistAPI::List)
      raise "next page is empty" if following[0].nil?
      raise "next page starts with the same contact id" if following[0]["id"] == page[0]["id"]
    end
  end

  def check_conversations
    conversation = step("conversations.create") do
      need!(@contact_id, "contact was not created")
      @client.conversations.create(from: { email: @email }, body: "Smoke test")
    end
    @conversation_id = conversation && conversation["id"]
    check_conversation_actions
    check_conversation_messages
  end

  def check_conversation_actions
    step("conversations.reply") do
      id = conversation_id!
      @client.conversations.reply(
        id, message_type: "reply", from: { type: "teammate", teammate_id: teammate_id! }, body: "Smoke reply"
      )
    end
    step("conversations.note") do
      note_from = { type: "teammate", teammate_id: teammate_id! }
      @client.conversations.reply(conversation_id!, message_type: "note", from: note_from, body: "Smoke note")
    end
    step("conversations.assign") do
      id = conversation_id!
      tid = teammate_id!
      @client.conversations.assign(id, teammate_id: tid, assignee_id: tid, assignee_type: "teammate")
    end
    step("conversations.unassign") do
      @client.conversations.unassign(conversation_id!, teammate_id: teammate_id!)
    end
    step("conversations.update close") do
      @client.conversations.update(conversation_id!, state: "closed", teammate_id: teammate_id!)
    end
  end

  def check_conversation_messages
    step("conversations.messages") do
      records = @client.conversations.messages(conversation_id!, with_notes: true).to_a
      raise "expected at least 3 messages, got #{records.size}" if records.size < 3

      @message_id = records.first["id"]
    end
    step("conversations.tag") do
      conversation = @client.conversations.tag(conversation_id!, message_id: message_id!, tags: "gist-api-smoke")
      tag = Array(conversation["tags"]).find { |record| record["name"] == "gist-api-smoke" }
      raise "tag gist-api-smoke is missing from the conversation" if tag.nil?

      @conversation_tag_id = tag["id"]
    end
    step("conversations.untag") do
      tag_id = need!(@conversation_tag_id, "the conversation was not tagged")
      @client.conversations.untag(conversation_id!, message_id: message_id!, tag_id: tag_id)
    end
  end

  def check_tags
    tag_name = "gist-api-smoke-#{Time.now.to_i}"
    tag = step("tags.create") { @client.tags.create(name: tag_name) }
    @smoke_tag_id = tag && tag["id"]
    params = { name: tag_name, contacts: [{ email: @email }] }
    step("tags.tag_contacts") do
      need!(@contact_id, "contact was not created")
      need!(@smoke_tag_id, "tag was not created")
      @client.tags.tag_contacts(**params)
    end
    step("tags.untag_contacts") do
      need!(@contact_id, "contact was not created")
      need!(@smoke_tag_id, "tag was not created")
      @client.tags.untag_contacts(**params)
    end
    step("tags.delete") { @client.tags.delete(need!(@smoke_tag_id, "tag was not created")) }
  end

  def check_contact_delete
    deleted = step("contacts.delete") { @client.contacts.delete(need!(@contact_id, "contact was not created")) }
    return skip("contacts.find after delete", "contacts.delete did not succeed") unless deleted

    # The API deletes contacts in a background job, so poll for the 404.
    expect_error("contacts.find after delete", GistAPI::NotFoundError) do
      10.times do
        @client.contacts.find(@contact_id)
        sleep 2
      end
    end
  end

  def check_errors
    expect_error("bad access token", GistAPI::AuthenticationError) do
      GistAPI::Client.new(access_token: "bad").teammates.list
    end
    expect_error("unreachable base_url", GistAPI::ConnectionError) do
      GistAPI::Client.new(access_token: "x", base_url: "https://10.255.255.1", open_timeout: 1).teammates.list
    end
  end

  def conversation_id!
    need!(@conversation_id, "conversation was not created")
  end

  def teammate_id!
    need!(@teammate_id, "no teammate is available")
  end

  def message_id!
    need!(@message_id, "no message is available")
  end

  def find_first(name, records, resource)
    return skip("#{name}.find", "#{name}.list failed") if records.nil?
    return skip("#{name}.find", "the list is empty") if records.empty?

    id = records.first["id"]
    step("#{name}.find") { resource.find(id) }
    id
  end

  def list_and_find(name, resource)
    records = step("#{name}.list") { resource.list.to_a }
    find_first(name, records, resource)
  end

  def step(name)
    result = yield
    puts "OK   #{name}"
    result
  rescue Skip => e
    puts "SKIP #{name}: #{e.message}"
  rescue StandardError => e
    @failures += 1
    puts "FAIL #{name}: #{e.class}: #{e.message}"
  end

  def skip(name, reason)
    puts "SKIP #{name}: #{reason}"
  end

  def need!(value, reason)
    raise Skip, reason if value.nil?

    value
  end

  def expect_error(name, error_class)
    step(name) do
      begin
        yield
      rescue error_class
        next
      end
      raise "expected #{error_class} to be raised"
    end
  end
end

api_key = ENV["GIST_API_KEY"].to_s
abort "Usage: GIST_API_KEY=<api key> [GIST_API_BASE_URL=<url>] ruby script/smoke.rb" if api_key.empty?

client_options = { access_token: api_key }
base_url = ENV["GIST_API_BASE_URL"].to_s
client_options[:base_url] = base_url unless base_url.empty?
Smoke.new(GistAPI::Client.new(**client_options)).run
