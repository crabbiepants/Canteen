import { defineProject } from "addonsim";

export default defineProject({
  addons: ["sim/addons/Canteen"],
  scenarios: "sim/scenarios",
  login: { level: 38, race: "NightElf", class: "DRUID" },
});
