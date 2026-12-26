// post_versions

import ModuleRegistry from "@/utility/ModuleRegistry";
import State from "@/utility/StateUtils";

import BlacklistQuickEdit from "@/components/BlacklistQuickEdit";

import "@/pages/post_versions/post_versions";

State.onReady(() => {
  void BlacklistQuickEdit.instance;

  ModuleRegistry.register("v_post-versions");
});
