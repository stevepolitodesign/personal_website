require "nokogiri"

module Jekyll
  class AnchorLink
    def initialize(jekyll_document)
      @jekyll_document = jekyll_document
    end

    def link_headings
      content = @jekyll_document.output
      doc = Nokogiri::HTML(content)

      doc.css("main h1, main h2, main h3, main h4, main h5, main h6").each do |heading|
        id = heading["id"]
        next unless id

        link = doc.create_element("a", "#", "class" => "heading-link", "href" => "##{id}", "aria-label" => heading.text)
        heading.add_child(" ")
        heading.add_child(link)
      end

      jekyll_document.output = doc.to_html
    end

    private

    attr_accessor :jekyll_document
  end
end
