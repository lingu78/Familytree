# Sets the App Store Connect fields that deliver does not handle, through the
# App Store Connect API: price (free), content rights, age rating, review
# contact and the build on the App Store version. Never submits for review.
require "digest"
require "json"
require "net/http"
require "uri"

class AscSetup
  BASE = "https://api.appstoreconnect.apple.com/v1/".freeze

  # Age rating answers. Släktträd has no mature content of any kind, no web
  # browser, no ads, no chat and nothing shared between users.
  AGE_RATING_FALSE = %w[
    gambling unrestrictedWebAccess lootBox advertising ageAssurance
    healthOrWellnessTopics messagingAndChat parentalControls userGeneratedContent
    seventeenPlus datingAndRelationships sharedLocation socialMedia socialMediaAgeRestricted
  ].freeze
  AGE_RATING_SKIP = %w[kidsAgeBand developerAgeRatingInfoUrl gracRatingClassificationNumber].freeze

  attr_reader :failures

  def initialize(token:, bundle_id:, version:)
    @token = token
    @bundle_id = bundle_id
    @version = version
    @failures = []
  end

  def run(review_contact: nil, build_only: false, duo_dir: nil)
    @app = get("apps", "filter[bundleId]" => @bundle_id)["data"].first or raise "No app for #{@bundle_id}"
    puts "App #{@app["id"]} (#{@app.dig("attributes", "name")}), primary locale #{@app.dig("attributes", "primaryLocale")}"
    unless build_only
      step("content rights") { content_rights }
      step("price") { free_price }
      step("age rating") { age_rating }
      step("review contact") { review_details(review_contact) } if review_contact
      step("iPhone Duo screenshots") { duo_screenshots(duo_dir) } if duo_dir && Dir.exist?(duo_dir)
    end
    step("build") { attach_latest_build }
    raise "Failed: #{@failures.join(", ")}" unless @failures.empty?
  end

  private

  def step(name)
    puts "== #{name}"
    yield
  rescue StandardError => e
    puts "!! #{name}: #{e.message}"
    @failures << name
  end

  def content_rights
    patch("apps/#{@app["id"]}", type: "apps", id: @app["id"],
          attributes: { contentRightsDeclaration: "DOES_NOT_USE_THIRD_PARTY_CONTENT" })
    puts "Does not use third-party content"
  end

  def free_price
    points = get("apps/#{@app["id"]}/appPricePoints", "filter[territory]" => "USA", "limit" => "200")["data"]
    free = points.find { |p| p.dig("attributes", "customerPrice").to_f.zero? } or raise "No free price point"
    body = {
      data: {
        type: "appPriceSchedules",
        relationships: {
          app: { data: { type: "apps", id: @app["id"] } },
          baseTerritory: { data: { type: "territories", id: "USA" } },
          manualPrices: { data: [{ type: "appPrices", id: "${price0}" }] }
        }
      },
      included: [{
        type: "appPrices",
        id: "${price0}",
        attributes: { startDate: nil },
        relationships: { appPricePoint: { data: { type: "appPricePoints", id: free["id"] } } }
      }]
    }
    request(Net::HTTP::Post, "appPriceSchedules", body: body)
    puts "Price set to free"
  end

  def editable_app_info
    infos = get("apps/#{@app["id"]}/appInfos")["data"]
    infos.find { |i| %w[PREPARE_FOR_SUBMISSION DEVELOPER_REJECTED REJECTED METADATA_REJECTED].include?(i.dig("attributes", "appStoreState") || i.dig("attributes", "state")) } || infos.first
  end

  def age_rating
    info = editable_app_info
    declaration = get("appInfos/#{info["id"]}/ageRatingDeclaration")["data"]
    attributes = {}
    declaration["attributes"].each_key do |key|
      next if AGE_RATING_SKIP.include?(key) || key.downcase.include?("override")
      attributes[key] = AGE_RATING_FALSE.include?(key) ? false : "NONE"
    end
    puts "Setting #{attributes.keys.sort.join(", ")}"
    patch("ageRatingDeclarations/#{declaration["id"]}", type: "ageRatingDeclarations", id: declaration["id"], attributes: attributes)
    puts "Age rating saved"
  end

  def app_store_version
    versions = get("apps/#{@app["id"]}/appStoreVersions", "filter[platform]" => "IOS", "limit" => "20")["data"]
    versions.find { |v| v.dig("attributes", "versionString") == @version } or raise "No App Store version #{@version}"
  end

  def review_details(contact)
    version = app_store_version
    attributes = {
      contactFirstName: contact[:first_name],
      contactLastName: contact[:last_name],
      contactEmail: contact[:email],
      contactPhone: contact[:phone],
      demoAccountRequired: false,
      notes: File.read(File.expand_path("review_notes.txt", __dir__)).strip
    }
    existing = request(Net::HTTP::Get, "appStoreVersions/#{version["id"]}/appStoreReviewDetail", allow_404: true)
    if existing && existing["data"]
      patch("appStoreReviewDetails/#{existing["data"]["id"]}", type: "appStoreReviewDetails", id: existing["data"]["id"], attributes: attributes)
    else
      request(Net::HTTP::Post, "appStoreReviewDetails", body: { data: {
        type: "appStoreReviewDetails", attributes: attributes,
        relationships: { appStoreVersion: { data: { type: "appStoreVersions", id: version["id"] } } }
      } })
    end
    puts "Review contact saved"
  end

  def attach_latest_build
    version = app_store_version
    builds = get("builds", "filter[app]" => @app["id"], "filter[preReleaseVersion.version]" => @version,
                           "filter[processingState]" => "VALID", "sort" => "-uploadedDate", "limit" => "1")["data"]
    if builds.empty?
      puts "No processed #{@version} build yet, skipping"
      return
    end
    build = builds.first
    request(Net::HTTP::Patch, "appStoreVersions/#{version["id"]}/relationships/build",
            body: { data: { type: "builds", id: build["id"] } })
    puts "Attached build #{build.dig("attributes", "version")} to version #{@version}"
  end

  # fastlane deliver does not know iPhone Duo yet, so upload those directly.
  # APP_IPHONE_DUO is accepted by the API but not yet in Apple's published spec.
  def duo_screenshots(dir)
    version = app_store_version
    localizations = get("appStoreVersions/#{version["id"]}/appStoreVersionLocalizations")["data"]
    localizations.each do |loc|
      locale = loc.dig("attributes", "locale")
      files = Dir[File.join(dir, locale, "*.png")].sort
      next if files.empty?
      sets = get("appStoreVersionLocalizations/#{loc["id"]}/appScreenshotSets")["data"]
      set = sets.find { |x| x.dig("attributes", "screenshotDisplayType") == "APP_IPHONE_DUO" }
      set ||= request(Net::HTTP::Post, "appScreenshotSets", body: { data: {
        type: "appScreenshotSets", attributes: { screenshotDisplayType: "APP_IPHONE_DUO" },
        relationships: { appStoreVersionLocalization: { data: { type: "appStoreVersionLocalizations", id: loc["id"] } } }
      } })["data"]
      get("appScreenshotSets/#{set["id"]}/appScreenshots")["data"].each do |old|
        request(Net::HTTP::Delete, "appScreenshots/#{old["id"]}")
      end
      files.each { |file| upload_screenshot(set["id"], file) }
      puts "#{locale}: #{files.size} iPhone Duo screenshots"
    end
  end

  def upload_screenshot(set_id, file)
    bytes = File.binread(file)
    shot = request(Net::HTTP::Post, "appScreenshots", body: { data: {
      type: "appScreenshots", attributes: { fileName: File.basename(file), fileSize: bytes.bytesize },
      relationships: { appScreenshotSet: { data: { type: "appScreenshotSets", id: set_id } } }
    } })["data"]
    shot.dig("attributes", "uploadOperations").each do |op|
      uri = URI(op["url"])
      req = Net::HTTPGenericRequest.new(op["method"], true, true, uri.request_uri)
      (op["requestHeaders"] || []).each { |h| req[h["name"]] = h["value"] }
      req.body = bytes.byteslice(op["offset"], op["length"])
      res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
      raise "Upload of #{file} -> #{res.code}" unless res.code.start_with?("2")
    end
    patch("appScreenshots/#{shot["id"]}", type: "appScreenshots", id: shot["id"],
          attributes: { uploaded: true, sourceFileChecksum: Digest::MD5.hexdigest(bytes) })
  end

  def get(path, params = {})
    request(Net::HTTP::Get, path, params: params)
  end

  def patch(path, data)
    request(Net::HTTP::Patch, path, body: { data: data })
  end

  def request(klass, path, params: {}, body: nil, allow_404: false)
    uri = URI.join(BASE, path)
    uri.query = URI.encode_www_form(params) unless params.empty?
    req = klass.new(uri)
    req["Authorization"] = "Bearer #{@token}"
    req["Content-Type"] = "application/json"
    req.body = JSON.generate(body) if body
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(req) }
    return nil if allow_404 && res.code == "404"
    raise "#{klass::METHOD} #{path} -> #{res.code}: #{res.body}" unless res.code.start_with?("2")
    res.body.to_s.empty? ? {} : JSON.parse(res.body)
  end
end
