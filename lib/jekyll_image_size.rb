require "cgi"
require "fastimage"
require "nokogiri"

module Jekyll
  # Tells the browser how much room each image needs, so the text around it
  # doesn't move when the image loads.
  class ImageSize
    def initialize(jekyll_document)
      @jekyll_document = jekyll_document
    end

    def add_sizes
      return unless jekyll_document.output&.include?("<img")

      doc = Nokogiri::HTML(jekyll_document.output)
      images = doc.css("main img[src^='/']:not([width]):not([height])")
      return if images.empty?

      images.each do |img|
        width, height = FastImage.size(path_to(img["src"]))
        next unless width

        img["width"] = width
        img["height"] = height
      end

      jekyll_document.output = doc.to_html
    end

    private

    attr_reader :jekyll_document

    def path_to(src)
      File.join(jekyll_document.site.source, CGI.unescapeURIComponent(src))
    end
  end
end
