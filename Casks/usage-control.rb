cask "usage-control" do
  version "4.2.0"
  sha256 "2ed94a7dcb2ccf26f9995649d00a8b3f6947be4b9b815abd16727a89d35f8b6c"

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
