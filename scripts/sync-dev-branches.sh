#!/bin/bash
set -e

RELEASE_BRANCH="main"
CSV_FILE="./branches.csv"

GITLAB_TOKEN="$GITLAB_TOKEN"
CI_PROJECT_ID="$CI_PROJECT_ID"
WEBHOOK_URL="$WEBHOOK_URL"
GITLAB_API_URL="https://gitlab.com/api/v4"

# ====== Git setup ======
git config --global user.email "your_email@example.com"
git config --global user.name "Your Name"

if [[ -z "$GITLAB_TOKEN" ]]; then
  echo "❌ Error: GITLAB_TOKEN is not set. Please export it before running the script."
  exit 1
fi

git remote set-url origin https://oauth2:${GITLAB_TOKEN}@gitlab.com/your-group/your-project.git
git fetch --all
git checkout "$RELEASE_BRANCH"
git pull origin "$RELEASE_BRANCH"

# ====== Parse CSV and loop through rows ======
tail -n +2 "$CSV_FILE" | while IFS=',' read -r branch username name id; do
branch=$(echo "$branch" | xargs)
username=$(echo "$username" | xargs)
name=$(echo "$name" | xargs)
member_id=$(echo "$id" | xargs)
MR_URL="$GITLAB_API_URL/projects/$CI_PROJECT_ID/merge_requests?state=opened&source_branch=$RELEASE_BRANCH&target_branch=$branch"

  echo "🔁 Syncing $branch with $RELEASE_BRANCH..."

  git checkout -B "$branch" "origin/$branch"
  git pull origin "$branch"

  if git merge --no-commit --no-ff "origin/$RELEASE_BRANCH"; then
    echo "✅ Merge clean for $branch. Committing and pushing..."
    if git commit -m "Auto-sync: Merged $RELEASE_BRANCH into $branch"; then
      git push origin "$branch"
    else
      echo "ℹ️ Nothing to commit for $branch. Likely already up to date."
    fi
  else
    echo "❌ Conflict detected while merging $RELEASE_BRANCH into $branch."
    git merge --abort

    echo "🔎 Checking for existing MR from $RELEASE_BRANCH to $branch..."
    MR_RESPONSE=$(curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
      "$MR_URL")

    if [[ "$MR_RESPONSE" != "[]" ]]; then
      echo "📭 An open MR already exists from $RELEASE_BRANCH to $branch. Skipping MR creation."
      continue
    fi

    echo "👤 Looking up GitLab user ID for username: $username"
    USER_INFO=$(curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
      "$GITLAB_API_URL/users?username=$username")

    ASSIGNEE_ID=$(echo "$USER_INFO" | jq -r '.[0].id')

    if [[ "$ASSIGNEE_ID" == "null" || -z "$ASSIGNEE_ID" ]]; then
      echo "⚠️ Failed to retrieve user ID for $username. Skipping assignee."
      ASSIGNEE_FLAG=""
    else
      ASSIGNEE_FLAG="--form assignee_id=$ASSIGNEE_ID"
    fi

    echo "📬 Creating merge request from $RELEASE_BRANCH to $branch..."

    curl --silent --fail --show-error \
      --request POST "$GITLAB_API_URL/projects/$CI_PROJECT_ID/merge_requests" \
      --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
      --form "source_branch=$RELEASE_BRANCH" \
      --form "target_branch=$branch" \
      --form "title=Auto-sync: Merge $RELEASE_BRANCH into $branch (conflict detected)" \
      --form "remove_source_branch=false" \
      $ASSIGNEE_FLAG \
      || echo "⚠️ Failed to create MR for $branch"
      
    echo "🔔 Notification sent to $username about the conflict in $branch."
    
    
    # Ping slack using the member_id to make a mention
    if [[ -n "$member_id" ]]; then
      echo "🔎 Checking for existing MR from $RELEASE_BRANCH to $branch..."
      MR_RESPONSE=$(curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        "$MR_URL")
        
      if [[ "$MR_RESPONSE" != "[]" ]]; then   
        MR_URL=$(echo "$MR_RESPONSE" | jq -r '.[0].web_url')
      fi
      
      curl -X POST -H 'Content-type: application/json' \
        --data "{\"text\": \"Hey <@${member_id}>, a merge conflict was detected while syncing $RELEASE_BRANCH into $branch. A <$MR_URL|merge request> has been created for you to resolve the conflict.\"}" \
        "$WEBHOOK_URL" || echo "⚠️ Failed to send Slack notification for $branch"
    else
      echo "⚠️ No member ID provided for Slack notification."
    fi
  fi

  echo "✅ Finished processing $branch"
done

echo "✅ All branches processed."