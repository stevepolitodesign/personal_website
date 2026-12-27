require "./lib/jekyll_image_link"
require "./lib/jekyll_anchor_link"
require "./lib/jekyll_code_block"
require "./lib/jekyll_image_size"
require "./lib/jekyll_video_placeholder"
require "./lib/jekyll_focusable_code"

Jekyll::Hooks.register [:documents], :post_render do |doc|
  Jekyll::ImageLink.new(doc).link_images
  Jekyll::AnchorLink.new(doc).link_headings
  Jekyll::CodeBlock.new(doc).prepare_code_blocks
  Jekyll::VideoPlaceholder.new(doc).add_placeholders
  Jekyll::FocusableCode.new(doc).make_focusable
end

Jekyll::Hooks.register [:documents, :pages], :post_render do |doc|
  Jekyll::ImageSize.new(doc).add_sizes
end
