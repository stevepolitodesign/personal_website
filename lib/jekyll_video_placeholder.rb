require "nokogiri"

module Jekyll
  # The YouTube player costs about a megabyte, so show its thumbnail and only load
  # the player when someone presses play. srcdoc replaces src in the frame until
  # its link is followed.
  class VideoPlaceholder
    def initialize(jekyll_document)
      @jekyll_document = jekyll_document
    end

    def add_placeholders
      doc = Nokogiri::HTML(jekyll_document.output)

      doc.css("main iframe[src^='https://www.youtube.com/embed/']").each do |iframe|
        iframe["srcdoc"] = placeholder(iframe["src"])
        iframe["allow"] = "autoplay; fullscreen"
        # YouTube refuses to play when it can't tell which site the player is on
        iframe["referrerpolicy"] = "strict-origin-when-cross-origin"
      end

      jekyll_document.output = doc.to_html
    end

    private

    attr_reader :jekyll_document

    def placeholder(src)
      id = src[%r{/embed/([\w-]+)}, 1]

      <<~HTML
        <style>
          a { position: absolute; inset: 0; display: grid; place-items: center; text-decoration: none; background: #212529 url(https://i.ytimg.com/vi/#{id}/hqdefault.jpg) center / cover; }
          span { padding: 0.5em 1em; background: #b02a37; color: #fff; font: bold 1.25rem sans-serif; }
        </style>
        <a href="#{src}&amp;autoplay=1"><span>&#9654; Play video</span></a>
      HTML
    end
  end
end
