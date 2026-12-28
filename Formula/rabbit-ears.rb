class RabbitEars < Formula
  desc "Self-hosted media server for movies, TV, music and YouTube videos"
  homepage "https://rabbitears-media.github.io/"
  license "MIT"

  livecheck do
    url :stable
    strategy :github_latest
  end

  depends_on "ffmpeg"

  on_macos do
    depends_on arch: :arm64

    on_arm do
      url "https://github.com/rabbitears-media/server/releases/download/v0.61.1/rabbit-ears-server-v0.61.1-darwin-arm64.tar.gz"
      sha256 "e687700eee287ec8001fe777516446c37178cdd9b8510161326d42fabf0ce522"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/rabbitears-media/server/releases/download/v0.61.1/rabbit-ears-server-v0.61.1-linux-amd64.tar.gz"
      sha256 "bc6c7f81c2d1d2e49afb67f0302f6989557befe5f19504c43be1a1c1b227c251"
    end
    on_arm do
      url "https://github.com/rabbitears-media/server/releases/download/v0.61.1/rabbit-ears-server-v0.61.1-linux-arm64.tar.gz"
      sha256 "14e80890f4456b4937a0cec8d4b0840f2590e024caed2d84e5e2b02ccff905f1"
    end
  end

  def install
    bin.install "rabbit-ears"
  end

  def caveats
    <<~EOS
      Once the service runs, open http://localhost:8477, or port 8477 of this
      host from another device on its network, to create the admin account.
      The service's database, caches and images are in:
        #{var}/rabbit-ears
      and its log is:
        #{var}/log/rabbit-ears.log

      The service's environment sets RABBIT_EARS_DB; run other commands
      against the same database with it, for example:
        RABBIT_EARS_DB=#{var}/rabbit-ears/rabbit-ears.db rabbit-ears reset-password <email>
      Other settings (RABBIT_EARS_PORT, RABBIT_EARS_URL, ...) are listed by
        rabbit-ears --help
      and set for the service as KEY=value lines in
        ~/.homebrew/services/rabbit-ears.env
      followed by brew services restart rabbit-ears.
    EOS
  end

  service do
    run opt_bin/"rabbit-ears"
    environment_variables RABBIT_EARS_DB: var/"rabbit-ears/rabbit-ears.db", PATH: std_service_path_env
    keep_alive true
    log_path var/"log/rabbit-ears.log"
    error_log_path var/"log/rabbit-ears.log"
  end

  test do
    assert_match "rabbit-ears #{version}", shell_output("#{bin}/rabbit-ears --version")

    port = free_port
    ENV["RABBIT_EARS_PORT"] = port.to_s
    ENV["RABBIT_EARS_DB"] = (testpath/"rabbit-ears.db").to_s
    pid = spawn bin/"rabbit-ears"
    begin
      health = nil
      30.times do
        sleep 1
        health = Utils.popen_read("curl", "-fsS", "--max-time", "5", "http://127.0.0.1:#{port}/api/v2/health")
        break if $CHILD_STATUS.success?
      end
      health = JSON.parse(health)
      assert_equal "ok", health["status"]
      assert_equal version.to_s, health["version"]
      assert health["setupRequired"]
    ensure
      Process.kill("TERM", pid)
      Process.wait(pid)
    end
    assert_path_exists testpath/"rabbit-ears.db"
  end
end
