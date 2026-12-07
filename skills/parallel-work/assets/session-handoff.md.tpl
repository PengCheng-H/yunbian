## 会话交接：{{TASK_ID}}

- 任务主题：{{TOPIC}}
- 分支：`{{BRANCH}}`
- worktree：`{{WORKTREE_PATH}}`
- 基线：{{BASE_REF}} @ {{BASE_SHA}}
- 当前 HEAD：{{HEAD_SHA}}

### 已做

<!-- TODO: 列出已完成并已提交的改动，带路径 -->

### 未提交改动

<!-- TODO: 逐条列路径与原因；没有就写“无” -->

- 

### 未做 / 下一步

1. 
2. 

### 阻塞与待人工确认

<!-- TODO: 凭证、部署、合并、产品决策等；没有就写“无” -->

- 

### 恢复命令

```bash
./scripts/task-worktree.sh status {{TASK_ID}}
cd {{WORKTREE_PATH}}
```
