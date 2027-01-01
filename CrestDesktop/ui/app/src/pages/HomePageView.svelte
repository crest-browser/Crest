<script lang="ts">
    import HomePage from "../setup/pages/HomePage.svelte";
    import { SetupHomePageModel } from "../setup/pages/SetupHomePageModel.svelte";
    import { HomePageConnection } from "./HomePageConnection.svelte";
    import "../setup/setup.css";

    const source = new HomePageConnection();
</script>

<div class="setup-window">
    <div class="setup-page">
        <HomePage makePage={() => new SetupHomePageModel(source)} />
    </div>
</div>
