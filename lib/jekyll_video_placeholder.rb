require "nokogiri"

module Jekyll
  # The YouTube player costs about a megabyte, so only load it when someone presses
  # play. srcdoc replaces src in the frame until its link is followed. The site's
  # stylesheet doesn't reach inside the frame, so this repeats what .button looks like.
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
      <<~HTML
        <style>
          @font-face { font-family: "Departure Mono"; src: url(/assets/fonts/departure-mono-400.woff2) format("woff2"); }
          body { display: grid; place-items: center; height: 100vh; margin: 0; background: #212529 url(/assets/images/dither/video.png) bottom left / 16px 360px repeat-x; image-rendering: pixelated; }
          a { padding: 11px 18px; color: #fff; font: 22px/22px "Departure Mono", monospace; -webkit-font-smoothing: none; text-decoration: none; background: #dc3545 url(/assets/images/dither/button-red.png) bottom left / 16px 44px repeat-x; }
          a:hover { transform: translate(-4px, -4px); box-shadow: 2px 2px #868e96, 4px 4px #868e96, 6px 6px #868e96, 8px 8px #868e96; }
          a:focus-visible { outline: 4px solid #fff; outline-offset: 4px; box-shadow: 0 0 0 4px #121416; }
          a:active { transform: none; box-shadow: none; background: #961c2a; }
        </style>
        <a href="#{src}&amp;autoplay=1">&#9654; Play video</a>
      HTML
    end
  end
end
