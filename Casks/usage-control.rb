cask "usage-control" do
  version "5.0.0"
  sha256 "77060daeb718e51a6cec8f7f4f43e0b6fdd727a40e8797cca7b3d5b8645e7384"

  url "https://github.com/Sheikh-Technologies/usage-control/releases/download/v#{version}/UsageControl-v#{version}-macos.dmg"
  name "Usage-control"
  desc "Local-first AI quota cockpit and Master Prompt optimizer (Liquid Glass)"
  homepage "https://github.com/Sheikh-Technologies/usage-control"

  depends_on macos: ">= :sonoma"

  app "Usage-control.app"

  zap trash: [
    "~/Library/Application Support/UsageControl",
    "~/Library/Preferences/dev.sheikhtechnologies.usage-control.plist",
  ]
end
