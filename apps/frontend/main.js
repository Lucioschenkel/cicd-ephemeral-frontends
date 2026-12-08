// Shows which preview is being served, plus the build info CI writes next to this file.
// Plain JavaScript with no dependencies or build step.

const previewName = () => {
  const { hostname } = window.location;
  if (!hostname || hostname === "localhost" || /^[\d.]+$/.test(hostname)) {
    return "a local copy";
  }
  // Previews are served at <deployment-name>.<base-domain>.
  return hostname.split(".")[0];
};

const showBuildInfo = (info) => {
  const list = document.querySelector("[data-build-info]");
  const fields = {
    pr: info.pr ? `#${info.pr}` : "",
    branch: info.branch,
    sha: info.sha ? info.sha.slice(0, 7) : "",
    deployedAt: info.deployedAt ? new Date(info.deployedAt).toLocaleString() : "",
  };
  for (const [name, value] of Object.entries(fields)) {
    const field = list.querySelector(`[data-field="${name}"]`);
    // textContent, never innerHTML: branch names come from contributors.
    field.textContent = value || "unknown";
  }
  list.hidden = false;
};

document.querySelector("[data-preview]").textContent = previewName();

fetch("build-info.json", { cache: "no-store" })
  .then((response) => (response.ok ? response.json() : null))
  .then((info) => info && showBuildInfo(info))
  .catch(() => {
    // No build info when the page is opened locally; nothing to show.
  });
