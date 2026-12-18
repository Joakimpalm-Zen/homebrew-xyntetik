class XyntetikDojo < Formula
  desc "One window of terminals for agent harnesses, with a bus between them"
  homepage "https://xyntetik.com/dojo/"
  url "https://github.com/Joakimpalm-Zen/xyntetik-dojo/archive/refs/tags/v0.4.0.tar.gz"
  sha256 "24a6a9003e22ece625a652c5fba6d9ccbfdbc05ea15e45911a1a4ac5e34f05f7"
  license "Apache-2.0"
  head "https://github.com/Joakimpalm-Zen/xyntetik-dojo.git", branch: "main"

  depends_on "python@3.14" => :build
  depends_on "rust" => :build
  depends_on macos: :sonoma

  def install
    ENV.prepend_path "PATH", Formula["python@3.14"].opt_libexec/"bin"
    # The compiler shim changes the final -O0 that aws-lc requires for its
    # jitter entropy source. Let Cargo's native builds use Apple's clang.
    ENV["CC_aarch64_apple_darwin"] = "/usr/bin/clang"
    ENV["CC_x86_64_apple_darwin"] = "/usr/bin/clang"
    # SwiftPM's own sandbox cannot start inside Homebrew's. The signature is ad hoc:
    # a build must not reach into the user's keychain.
    system "make", "app", "SWIFT_BUILD_FLAGS=--disable-sandbox", "SIGN=-"
    prefix.install "build/XyntetikDojo.app"
    bin.install_symlink prefix/"XyntetikDojo.app/Contents/Resources/tools/dojo-mcp.py" => "dojo"
    cd "bocka" do
      system "swift", "build", "--disable-sandbox", "--force-resolved-versions", "-c", "release", "--product", "bocka"
      bin.install ".build/release/bocka"
    end
    bin.install_symlink "bocka" => "bocka-relay"
    cd "deshi" do
      system "cargo", "install", *std_cargo_args
    end
    (bin/"xyntetik-dojo").write <<~SH
      #!/bin/sh
      exec open "#{opt_prefix}/XyntetikDojo.app" "$@"
    SH
  end

  def caveats
    <<~EOS
      Open Xyntetik Dojo with:
        xyntetik-dojo

      The app was built on this Mac and lives in Homebrew's prefix, not in /Applications:
        #{opt_prefix}/XyntetikDojo.app
      It is signed ad hoc, so macOS asks again for the Desktop, Documents and the
      local network after each upgrade.
    EOS
  end

  test do
    app = prefix/"XyntetikDojo.app"
    system "codesign", "--verify", "--deep", "--strict", app
    %w[dojo bocka deshi].each do |command|
      assert_equal "#{command} #{version}", shell_output("#{bin}/#{command} --version").strip
    end
    assert_equal "dojo-runner #{version}", shell_output("#{bin}/dojo runner --version").strip
    assert_match '"supervisor":null', shell_output("#{bin}/dojo runner status --if-running --json")
    assert_equal (bin/"bocka").realpath, (bin/"bocka-relay").realpath
    plist = app/"Contents/Info.plist"
    assert_match version.to_s, shell_output("/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' #{plist}")
  end
end
