import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";
import { execSync } from "child_process";
import path from "node:path";
import fs from "node:fs";

export default function (pi: ExtensionAPI) {
  // Helper to run shell commands and return output
  const run = (cmd: string, cwd?: string) => {
    return execSync(cmd, { cwd, encoding: "utf8" }).trim();
  };

  pi.on("session_start", async () => {
    if (pi.ui && typeof pi.ui.notify === 'function') {
      pi.ui.notify("Orchestrator extension loaded!", "info");
    }
  });

  pi.registerTool({
    name: "orchestrator_start_issue",
    label: "Start Issue Implementation",
    description: "Fetches a GitHub issue, creates a new branch, and sets up a git worktree for implementation.",
    parameters: Type.Object({
      issueId: Type.String({ description: "The GitHub issue number (e.g., '123')" }),
      repo: Type.String({ description: "The repository in 'owner/repo' format" }),
    }),
    async execute(toolCallId, params, signal, onUpdate, ctx) {
      const { issueId, repo } = params;
      const branchName = `fix/issue-${issueId}`;
      const worktreePath = path.join(process.cwd(), `worktrees/issue-${issueId}`);

      try {
        onUpdate?.({ content: [{ type: "text", text: `Fetching issue ${issueId}...` }] });
        
        // 1. Fetch issue details
        const issueDetails = run(`gh issue view ${issueId} --repo ${repo}`, ctx.cwd);

        // 2. Create branch and worktree
        onUpdate?.({ content: [{ type: "text", text: `Creating branch ${branchName} and worktree at ${worktreePath}...` }] });
        
        // Ensure worktrees directory exists
        if (!fs.existsSync(path.join(ctx.cwd, "worktrees"))) {
          fs.mkdirSync(path.join(ctx.cwd, "worktrees"));
        }

        // We need to be in the repo root for git commands
        // Assuming ctx.cwd is the repo root
        run(`git fetch origin`, ctx.cwd);
        run(`git checkout -b ${branchName}`, ctx.cwd);
        run(`git worktree add ${worktreePath} ${branchName}`, ctx.cwd);

        return {
          content: [
            { type: "text", text: `Successfully prepared implementation for issue #${issueId}.` },
            { type: "text", text: `Issue Details:\n${issueDetails}` },
            { type: "text", text: `\nYour isolated workspace is at: \`${worktreePath}\`` },
            { type: "text", text: `Please navigate to that directory and begin implementation.` }
          ],
          details: { worktreePath, branchName },
        };
      } catch (error: any) {
        return {
          content: [{ type: "text", text: `Error starting issue implementation: ${error.message}` }],
          isError: true,
        };
      }
    },
  });

  pi.registerTool({
    name: "orchestrator_submit_issue",
    label: "Submit Issue Implementation",
    description: "Commits changes in the worktree, pushes the branch, and opens a Pull Request.",
    parameters: Type.Object({
      issueId: Type.String({ description: "The GitHub issue number" }),
      repo: Type.String({ description: "The repository in 'owner/repo' format" }),
      worktreePath: Type.String({ description: "The path to the worktree created for this issue" }),
      prTitle: Type.String({ description: "The title of the Pull Request" }),
      prBody: Type.String({ description: "The body/description of the Pull Request" }),
    }),
    async execute(toolCallId, params, signal, onUpdate, ctx) {
      const { issueId, repo, worktreePath, prTitle, prBody } = params;

      try {
        onUpdate?.({ content: [{ type: "text", text: `Committing changes in ${worktreePath}...` }] });

        // 1. Commit and Push from within the worktree
        run(`git add .`, worktreePath);
        // Check if there are changes to commit
        const status = run(`git status --porcelain`, worktreePath);
        if (status) {
          run(`git commit -m "fix: implement issue #${issueId}"`, worktreePath);
          run(`git push origin HEAD`, worktreePath);
        }

        // 2. Create PR
        onUpdate?.({ content: [{ type: "text", text: `Creating Pull Request...` }] });
        const prUrl = run(`gh pr create --repo ${repo} --title "${prTitle}" --body "${prBody}"`, ctx.cwd);

        // 3. Cleanup worktree
        onUpdate?.({ content: [{ type: "text", text: `Cleaning up worktree...` }] });
        run(`git worktree remove ${worktreePath}`, ctx.cwd);

        return {
          content: [
            { type: "text", text: `Successfully implemented issue #${issueId}!` },
            { type: "text", text: `Pull Request created: ${prUrl}` }
          ],
        };
      } catch (error: any) {
        return {
          content: [{ type: "text", text: `Error submitting implementation: ${error.message}` }],
          isError: true,
        };
      }
    },
  });
}
