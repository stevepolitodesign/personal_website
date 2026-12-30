module Jekyll
  class Screenshot
    # The image is twice this size, so that it's sharp on phones
    VIEWPORT = {width: 800, height: 400, deviceScaleFactor: 2, mobile: false}

    def initialize(driver, path, selector, destination)
      @driver = driver
      @path = path
      @selector = selector
      @destination = destination
    end

    def generate_screenshot_from_file
      driver.execute_cdp("Emulation.setDeviceMetricsOverride", **VIEWPORT)
      driver.get(path)
      wait_for_background
      element = driver.find_element(:css, selector)
      screenshot = element.screenshot_as(:png)
      File.binwrite(destination, screenshot)
    end

    private

    attr_reader :driver, :path, :selector, :destination

    # assets/js/pixels.js draws it once the font has loaded, and then sets the canvas's size
    def wait_for_background
      Selenium::WebDriver::Wait.new(timeout: 10).until do
        driver.execute_script("return document.querySelector('canvas').style.width !== ''")
      end
    end
  end
end
